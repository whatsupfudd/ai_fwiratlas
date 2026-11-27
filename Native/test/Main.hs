{-# LANGUAGE OverloadedStrings #-}
{-# LANGUAGE OverloadedRecordDot #-}
module Main where

import qualified Data.Aeson as A
import qualified Data.Text.IO as T
import qualified Data.Map.Strict as M
import Control.Monad (unless)
import Wapp.Apps.FwirAtlas.Types
import qualified Wapp.Apps.FwirAtlas.Projection as P

assert :: String -> Bool -> IO ()
assert name passed = unless passed (fail name)

main :: IO ()
main = do
  -- Run from Natives (stack test / cabal test); fixtures reside in project root.
  text <- T.readFile "test/fixtures/specimen.json"
  w <- either (fail . show) pure (P.decodeWorkflow text)
  let req = Request "" "" "" "" "capabilities" "" 1 1
  assert "3 states" (length (P.states w) == 3)
  assert "lookup prepare" (M.member "prepare" (P.byId w))
  assert "2 routes" (sum (map (length . P.routes) (P.states w)) == 2)
  assert "1 recorded blocker" (P.field "blockerCount" (P.summary w) == A.toJSON (1::Int))
  assert "recorded eligibility" (P.field "recordedReleaseEligible" (P.summary w) == A.Bool False)
  let result = P.project States req w
  assert "bounded state page" (case result of
    Right x -> length (P.arr (P.field "items" x)) == 1 && P.field "hasMore" x == A.Bool True
    _ -> False)
  assert "duplicate rejected" (case P.decodeWorkflow "{\"root\":{\"states\":[{\"identity\":\"a\"},{\"identity\":\"a\"}]}}" of
    Left _ -> True; _ -> False)
  assert "invalid request rejected" (case validate (req { limit = 101 }) of Left _ -> True; _ -> False)
  assert "identical comparison" (P.field "changedCount" (P.compareProjection req w w) == A.toJSON (0::Int))
  assert "missing revision UUID rejected" (case uid "not-uuid" of Left _ -> True; _ -> False)
  assert "unknown category rejected" (case P.project Semantics (req {category="nope"}) w of Left _ -> True; _ -> False)
  assert "source without attachment" (P.field "hashStatus" (P.sourceProjection req w Nothing Nothing) == A.String "not_attached")
  putStrLn "PASS: Haskell projection and request checks"
