{-# LANGUAGE OverloadedStrings #-}
{-# LANGUAGE OverloadedRecordDot #-}
module Wapp.Apps.FwirAtlas.Read (execute) where

import Data.Aeson (Value, object, (.=), eitherDecodeStrict')
import qualified Data.Text.Encoding as TE
import qualified Data.Vector as V
import qualified Data.UUID as U
import Data.Text (Text)
import qualified Hasql.Pool as Pool
import qualified Hasql.Session as Session
import Hasql.Statement (Statement)
import Wapp.Apps.FwirAtlas.Types
import qualified Wapp.Apps.FwirAtlas.Statements as S
import qualified Wapp.Apps.FwirAtlas.Projection as P

run :: Pool.Pool -> Statement a b -> a -> IO (Either AtlasError b)
run pool stmt args = do
  result <- Pool.use pool (Session.statement args stmt)
  -- Never leak DB diagnostics, query parameters or connection details to a client.
  pure $ either (const (Left DatabaseUnavailable)) Right result

rows :: Request -> V.Vector Text -> Either AtlasError Value
rows req xs = pageRows req <$> traverse decode (V.toList xs)
  where decode = either (const (Left DatabaseUnavailable)) Right . eitherDecodeStrict' . TE.encodeUtf8

execute :: Pool.Pool -> Action -> Request -> IO (Either AtlasError Value)
execute pool action req = case action of
  Catalog -> fmap (>>= rows req) $ run pool S.catalogStmt (req.query, req.limit+1, offset req)
  Revisions -> case uid req.workflow of
    Left e -> pure (Left e)
    Right w -> fmap (>>= rows req) $ run pool S.revisionsStmt (w, req.limit+1, offset req)
  Compare -> case (uid req.revision, uid req.otherRevision) of
    (Right a, Right b) -> do
      result <- run pool S.compareStmt (a,b)
      pure $ do
        (old,new) <- result >>= maybe (Left NotFound) Right
        wa <- P.decodeWorkflow old
        wb <- P.decodeWorkflow new
        Right $ object ["revision" .= U.toText a,"otherRevision" .= U.toText b,
          "result" .= P.compareProjection req wa wb]
    _ -> pure (Left (InvalidRequest "Two revision UUIDs are required."))
  _ -> case uid req.revision of
    Left e -> pure (Left e)
    Right rev -> do
      row <- run pool S.revisionStmt rev
      case row >>= maybe (Left NotFound) Right of
        Left e -> pure (Left e)
        Right (workflow, revisionId, document, digest) -> case P.decodeWorkflow document of
          Left e -> pure (Left e)
          Right w -> do
            projection <- case action of
              Source -> do
                source <- run pool S.sourceStmt rev
                pure $ do
                  (body, hash) <- source >>= maybe (Left NotFound) Right
                  Right (P.sourceProjection req w body hash)
              Document -> pure $ Right $ object ["document" .= document]
              _ -> pure $ P.project action req w
            pure $ do
              value <- projection
              Right $ object ["workflow" .= U.toText workflow,
                "revision" .= U.toText revisionId, "sha256" .= digest, "result" .= value]
