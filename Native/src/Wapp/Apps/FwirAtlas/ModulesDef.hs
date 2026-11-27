{-# LANGUAGE ForeignFunctionInterface #-}
{-# LANGUAGE OverloadedStrings #-}
module Wapp.Apps.FwirAtlas.ModulesDef (exports, ew_plugin_init) where

import Data.Text (Text)
import qualified Native.Registry as Rg
import qualified Native.ABI as ABI
import Wapp.Apps.FwirAtlas.Types
import Wapp.Apps.FwirAtlas.Ops (NativeLibFunction, operation)

exports :: [(Text, [(Text, NativeLibFunction)])]
exports = [("skills.atlas", [
    ("catalog", operation Catalog)
  , ("revisions", operation Revisions)
  , ("open", operation Open)
  , ("topology", operation Topology)
  , ("states", operation States)
  , ("state", operation StateDetail)
  , ("semantics", operation Semantics)
  , ("definition", operation Definition)
  , ("assurance", operation Assurance)
  , ("source", operation Source)
  , ("compare", operation Compare)
  , ("document", operation Document)
  ])]

ew_plugin_init :: IO ()
ew_plugin_init = do
  _ <- Rg.registerExportsWithABI ABI.nativeABI exports
  pure ()

foreign export ccall "ew_plugin_init" ew_plugin_init :: IO ()
