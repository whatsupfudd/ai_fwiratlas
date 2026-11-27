module Intl.Translation_en exposing (globDict)

import Dict as D exposing (fromList)

import LocSupport exposing (Translation, n, t, s)



globDict = fromList [
    ("FWIR Atlas", n [
        ("title", s "FWIR Atlas")
        , ("description", s "Catalog of skills for AgentKit.")
      ])
  ]
