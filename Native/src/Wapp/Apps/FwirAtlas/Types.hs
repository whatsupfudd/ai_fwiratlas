{-# LANGUAGE OverloadedStrings #-}
{-# LANGUAGE OverloadedRecordDot #-}
{-# LANGUAGE DuplicateRecordFields #-}
module Wapp.Apps.FwirAtlas.Types where

import Data.Aeson (Value, FromJSON(..), ToJSON(..), withObject, (.:?), (.!=), object, (.=))
import Data.Text (Text)
import qualified Data.Text as T
import Data.UUID (UUID)
import qualified Data.UUID as U
import Data.Int (Int32)

-- Only external UUIDs cross the Native boundary. No browser principal fields.
data Request = Request {
    workflow :: Text
  , revision :: Text
  , otherRevision :: Text
  , query :: Text
  , category :: Text
  , selector :: Text
  , page :: Int32
  , limit :: Int32
  } deriving (Show, Eq)

instance FromJSON Request where
  parseJSON = withObject "Atlas request" $ \o -> Request
    <$> (o .:? "workflow" .!= "")
    <*> (o .:? "revision" .!= "")
    <*> (o .:? "otherRevision" .!= "")
    <*> (o .:? "query" .!= "")
    <*> (o .:? "category" .!= "capabilities")
    <*> (o .:? "selector" .!= "")
    <*> (o .:? "page" .!= 1)
    <*> (o .:? "limit" .!= 30)

instance ToJSON Request where
  toJSON r = object ["workflow" .= r.workflow,"revision" .= r.revision,
    "otherRevision" .= r.otherRevision,"query" .= r.query,"category" .= r.category,
    "selector" .= r.selector,"page" .= r.page,"limit" .= r.limit]

data Action = Catalog | Revisions | Open | Topology | States | StateDetail
  | Semantics | Definition | Assurance | Source | Compare | Document
  deriving (Eq, Show)

data AtlasError = InvalidRequest Text | NotFound | InvalidDocument Text
  | DatabaseUnavailable | ResultTooLarge deriving (Eq, Show)

failure :: AtlasError -> Value
failure err = object ["ok" .= False, "code" .= code, "message" .= message]
  where
    code :: Text
    message :: Text
    (code, message) = case err of
      InvalidRequest t -> ("invalid_request", t)
      NotFound -> ("not_found", "Revision not found or not shared.")
      InvalidDocument t -> ("invalid_document", t)
      DatabaseUnavailable -> ("database_unavailable", "Atlas catalog is unavailable.")
      ResultTooLarge -> ("result_too_large", "Result exceeds the server response limit; narrow the request.")

success :: Request -> Value -> Value
success req value = object ["ok" .= True, "request" .= req, "data" .= value]

validate :: Request -> Either AtlasError Request
validate r
  | r.page < 1 || r.page > 10000 || r.limit < 1 || r.limit > 100 = bad
  | any ((> 1000) . T.length) [r.workflow,r.revision,r.otherRevision,r.selector] = bad
  | T.length r.query > 500 || T.length r.category > 40 = bad
  | otherwise = Right r
  where bad = Left (InvalidRequest "Invalid page, limit or field length.")

uid :: Text -> Either AtlasError UUID
uid = maybe (Left (InvalidRequest "A valid UUID is required.")) Right . U.fromText

offset :: Request -> Int32
offset r = (r.page - 1) * r.limit

pageOf :: Request -> [Value] -> Value
pageOf r values = object ["items" .= take n (drop start values),
  "page" .= r.page, "limit" .= r.limit, "total" .= length values,
  "hasMore" .= (start+n < length values)]
  where start = fromIntegral (offset r); n = fromIntegral r.limit

-- DB-backed lists fetch one lookahead row, not an unbounded count.
pageRows :: Request -> [Value] -> Value
pageRows r values = object ["items" .= take n values,
  "page" .= r.page, "limit" .= r.limit, "hasMore" .= (length values > n)]
  where n = fromIntegral r.limit
