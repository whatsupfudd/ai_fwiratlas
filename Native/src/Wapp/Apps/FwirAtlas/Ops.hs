module Wapp.Apps.FwirAtlas.Ops (NativeLibFunction, operation) where

import qualified Data.ByteString.Lazy as Lbs
import Data.Text (Text)

import qualified Data.Aeson as A

import Hasql.Pool (Pool)

import Wapp.Apps.FwirAtlas.Types
import qualified Wapp.Apps.FwirAtlas.Read as R

-- Structurally identical to the EasyWordy ABI, avoiding a dependency on its core.
type NativeLibFunction = Pool -> (A.Value, Maybe Text) -> IO (Either String Lbs.ByteString)

operation :: Action -> NativeLibFunction
operation action pool (raw, _) = do
  -- The current EW host supplies Nothing. Never interpret an input field or
  -- unverified context string as a principal. All reads use the shared-only view.
  responseValue <- case A.fromJSON raw of
    A.Error _ -> pure (failure (InvalidRequest "Invalid Atlas parameters."))
    A.Success request -> case validate request of
      Left e -> pure (failure e)
      Right valid -> fmap (either failure (success valid)) (R.execute pool action valid)
  let response = A.encode responseValue
  -- The serialized result limit is separate from the stored specimen limit.
  -- EasyWordy transport may impose a smaller limit; verify in integration.
  pure $ Right $ if Lbs.length response > 4194304
    then A.encode (failure ResultTooLarge) else response
