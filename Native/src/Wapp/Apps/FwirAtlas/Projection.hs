{-# LANGUAGE OverloadedStrings #-}
{-# LANGUAGE OverloadedRecordDot #-}
module Wapp.Apps.FwirAtlas.Projection where

import Data.Aeson (Value(..), object, (.=), eitherDecodeStrict', encode)
import qualified Data.Aeson.Key as K
import qualified Data.Aeson.KeyMap as KM
import qualified Data.Vector as V
import qualified Data.Map.Strict as M
import qualified Data.Set as Set
import qualified Data.ByteString.Lazy as Lbs
import Data.List (sortOn)
import Data.Maybe (fromMaybe)
import Data.Text (Text)
import qualified Data.Text as T
import qualified Data.Text.Encoding as TE
import Wapp.Apps.FwirAtlas.Types

field :: Text -> Value -> Value
field k (Object o) = fromMaybe Null (KM.lookup (K.fromText k) o)
field _ _ = Null

at :: [Text] -> Value -> Value
at keys v = foldl (flip field) v keys

asText :: Value -> Text
asText (String t) = t
asText Null = ""
asText v = TE.decodeUtf8 (Lbs.toStrict (encode v))

textAt :: [Text] -> Value -> Text
textAt path = asText . at path

arr :: Value -> [Value]
arr (Array xs) = V.toList xs
arr _ = []

entries :: Value -> [(Text, Value)]
entries (Object o) = sortOn fst [(K.toText k,v) | (k,v) <- KM.toList o]
entries _ = []

fallback :: Text -> Text -> Text
fallback defaultValue t = if T.null t then defaultValue else t

data Route = Route {
    handoff :: Text
  , targetKind :: Text
  , targetState :: Text
  , declaration :: Value
  } deriving (Show, Eq)

data State = State {
    stateId :: Text
  , label :: Text
  , kind :: Text
  , phase :: Text
  , cases :: [Value]
  , routes :: [Route]
  , raw :: Value
  } deriving (Show, Eq)

data Workflow = Workflow {
    title :: Text
  , initial :: Text
  , states :: [State]
  , byId :: M.Map Text State
  , issues :: [Value]
  , doc :: Value
  } deriving (Show, Eq)

parseRoute :: Value -> Route
parseRoute v = Route (textAt ["on"] v) k dst v
  where
    target = case at ["control","target"] v of
      Null -> field "target" v
      x -> x
    dst = textAt ["state"] target
    k = fallback (if T.null dst then "unknown" else "goto") (textAt ["kind"] target)

parseState :: Value -> Either AtlasError State
parseState v = case field "identity" v of
  String ident | not (T.null ident) && T.length ident <= 1000 ->
    Right $ State ident (fallback ident (textAt ["label"] v))
      (fallback "unknown" (textAt ["body","kind"] v))
      (fallback "unassigned" (textAt ["metadata","sourceStep"] v))
      (arr (field "cases" v)) (map parseRoute (arr (field "routes" v))) v
  _ -> Left (InvalidDocument "State identity must be a nonempty string of at most 1,000 characters.")

decodeWorkflow :: Text -> Either AtlasError Workflow
decodeWorkflow text = do
  rawDoc <- either (const (Left (InvalidDocument "Invalid JSON."))) Right
    (eitherDecodeStrict' (TE.encodeUtf8 text))
  ss <- case at ["root","states"] rawDoc of
    Array xs | V.length xs <= 6000 -> traverse parseState (V.toList xs)
    _ -> Left (InvalidDocument "Expected root.states array with at most 6,000 entries.")
  let by = M.fromList [(s.stateId,s) | s <- ss]
  if M.size by /= length ss then Left (InvalidDocument "Duplicate state identity.") else
    Right $ Workflow (fallback (fallback "Untitled workflow" (textAt ["identity","name"] rawDoc))
      (textAt ["identity","displayName"] rawDoc)) (textAt ["root","initial"] rawDoc)
      ss by (arr (at ["validation","issues"] rawDoc)) rawDoc

categories :: [Text]
categories = ["capabilities","policies","predicates","invariants","knowledge",
  "dependencies","schemas","signals","operations","sources","batches","extensions"]

catalogItems :: Text -> Workflow -> [(Text, Value)]
catalogItems cat w = case cat of
  "schemas" -> entries (at ["schemaCatalog","$defs"] w.doc)
  "extensions" -> entries (field "extensions" w.doc)
  _ -> zipWith (\i v -> (name i v,v)) [0::Int ..] values
  where
    values = arr $ at (case cat of
      "signals" -> ["contract","signalSchemas"]
      "operations" -> ["pureOperations"]
      "sources" -> ["extensions","sourceCatalog"]
      "batches" -> ["extensions","parallelBatches"]
      _ -> [cat]) w.doc
    name i v = fallback ("Item " <> T.pack (show (i+1))) $ firstNonempty
      [textAt [k] v | k <- case cat of
         "capabilities" -> ["alias","ref"]
         "sources" -> ["provider","id"]
         "policies" -> ["ref","id"]
         _ -> ["id","name","ref"]]
    firstNonempty = foldr (\x y -> if T.null x then y else x) ""

matches :: Text -> Value -> Bool
matches q = T.isInfixOf (T.toCaseFold (T.strip q)) . T.toCaseFold . asText

isBlocking :: Value -> Bool
isBlocking v = T.toLower (textAt ["severity"] v) `elem` ["blocking","error","critical"]

stateCard :: State -> Value
stateCard s = object ["identity" .= s.stateId, "label" .= s.label, "kind" .= s.kind,
  "phase" .= s.phase, "cases" .= length s.cases, "routes" .= length s.routes]

routeCard :: Workflow -> State -> Route -> Value
routeCard w s r = object ["from" .= s.stateId, "handoff" .= r.handoff,
  "targetKind" .= r.targetKind, "targetState" .= r.targetState,
  "missingTarget" .= (r.targetKind == "goto" && not (M.member r.targetState w.byId)),
  "matchingCases" .= [c | c <- s.cases, textAt ["handoff"] c == r.handoff],
  "declaration" .= r.declaration]

summary :: Workflow -> Value
summary w = object ["title" .= w.title, "identity" .= field "identity" w.doc,
  "schema" .= field "schema" w.doc, "status" .= field "representationStatus" w.doc,
  "initial" .= w.initial, "stateCount" .= length w.states,
  "routeCount" .= sum (map (length . routes) w.states),
  "gotoCount" .= length [r | s <- w.states, r <- s.routes, r.targetKind == "goto"],
  "missingGotoCount" .= length [r | s <- w.states, r <- s.routes, r.targetKind == "goto", M.notMember r.targetState w.byId],
  "issueCount" .= length w.issues, "blockerCount" .= length (filter isBlocking w.issues),
  "recordedReleaseEligible" .= at ["validation","releaseEligible"] w.doc,
  "categories" .= [object ["category" .= c, "count" .= length (catalogItems c w)] | c <- categories]]

project :: Action -> Request -> Workflow -> Either AtlasError Value
project action req w = case action of
  Open -> Right (summary w)
  Topology -> Right $ object ["initial" .= w.initial, "nodes" .= map stateCard w.states,
    "routes" .= [object ["from" .= s.stateId, "index" .= i, "handoff" .= r.handoff,
      "targetKind" .= r.targetKind, "targetState" .= r.targetState,
      "missingTarget" .= (r.targetKind == "goto" && M.notMember r.targetState w.byId)]
      | s <- w.states, (i,r) <- zip [0::Int ..] s.routes]]
  States -> Right $ pageOf req [stateCard s | s <- w.states, matches req.query s.raw]
  StateDetail -> case M.lookup req.selector w.byId of
    Nothing -> Left NotFound
    Just s -> Right $ object ["state" .= stateCard s, "declaration" .= s.raw,
      "outgoing" .= pageOf req [routeCard w s r | r <- s.routes],
      "incoming" .= pageOf req [stateCard x | x <- w.states,
        any (\r -> r.targetKind == "goto" && r.targetState == s.stateId) x.routes]]
  Semantics -> do
    checkCategory
    Right $ pageOf req [object ["index" .= i, "name" .= name, "category" .= req.category,
      "summary" .= T.take 300 (asText v)] | (i,(name,v)) <- indexed,
      matches req.query (object ["name" .= name,"value" .= v])]
  Definition -> do
    checkCategory
    case reads (T.unpack req.selector) :: [(Int,String)] of
      [(i,"")] | i >= 0 -> case drop i indexed of
        (j,(name,v)):_ -> Right $ object ["index" .= j, "name" .= name,
          "category" .= req.category,"declaration" .= v]
        _ -> Left NotFound
      _ -> Left (InvalidRequest "Definition selector must be the zero-based catalog index.")
  Assurance -> Right $ object ["recordedReleaseEligible" .= at ["validation","releaseEligible"] w.doc,
    "validationStatus" .= at ["validation","status"] w.doc,
    "issues" .= pageOf req [v | v <- w.issues, case T.toLower req.query of
      "blocking" -> isBlocking v
      "warning" -> T.toLower (textAt ["severity"] v) == "warning"
      _ -> matches req.query v],
    "blockers" .= length (filter isBlocking w.issues),
    "dependencyCount" .= length (catalogItems "dependencies" w)]
  _ -> Left (InvalidRequest "Unsupported projection action.")
  where
    checkCategory = if req.category `elem` categories then Right () else Left (InvalidRequest "Unknown semantic category.")
    indexed = zip [0::Int ..] (catalogItems req.category w)

sourceProjection :: Request -> Workflow -> Maybe Text -> Maybe Text -> Value
sourceProjection req w body digest = object ["source" .= field "source" w.doc,
  "sections" .= pageOf req (arr (at ["provenance","sourceCoverage"] w.doc)),
  "attachmentSha256" .= digest, "hashStatus" .= verdict,
  "lines" .= pageOf req [object ["line" .= i,"text" .= line] | (i,line) <- zip [1::Int ..] sourceLines]]
  where
    expected = T.strip $ fromMaybe declared (T.stripPrefix "sha256:" declared)
    declared = T.toLower (T.strip (textAt ["source","sha256"] w.doc))
    verdict :: Text
    verdict = case digest of
      Nothing -> "not_attached"
      Just d | T.length expected /= 64 || not (T.all (`elem` ("0123456789abcdef" :: String)) expected) -> "unverified"
             | d == expected -> "match"
             | otherwise -> "mismatch"
    -- Same newline normalization as the browser, without changing hashed bytes.
    sourceLines = maybe [] (T.splitOn "\n" . T.replace "\r" "\n" . T.replace "\r\n" "\n") body

compareProjection :: Request -> Workflow -> Workflow -> Value
compareProjection req a b = object ["method" .= ("structural_json_equality" :: Text),
  "addedCount" .= Set.size added, "removedCount" .= Set.size removed,
  "changedCount" .= length changed, "stateChanges" .= pageOf req changes,
  "topLevelChanges" .= [k | k <- Set.toAscList keys, lookupKey k a.doc /= lookupKey k b.doc]]
  where
    ak = M.keysSet a.byId; bk = M.keysSet b.byId
    added = bk `Set.difference` ak; removed = ak `Set.difference` bk
    changed = [k | k <- Set.toAscList (Set.intersection ak bk), M.lookup k a.byId /= M.lookup k b.byId]
    keys = Set.fromList (map fst (entries a.doc) ++ map fst (entries b.doc))
    lookupKey k (Object o) = KM.lookup (K.fromText k) o
    lookupKey _ _ = Nothing
    change t k = object ["identity" .= k,"change" .= (t::Text)]
    changes = map (change "added") (Set.toAscList added) ++ map (change "removed") (Set.toAscList removed) ++ map (change "changed") changed
