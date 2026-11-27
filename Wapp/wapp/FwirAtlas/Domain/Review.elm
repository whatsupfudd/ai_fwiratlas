module FwirAtlas.Domain.Review exposing (Request, View(..), decoder, viewOptions)

import Json.Decode as D exposing (Decoder)


type View
    = Overview | States | Semantics | Assurance | Source | StateDetail


type alias Request =
    { document : String, view : View, query : String, category : String, selector : String, page : Int }


viewOptions : List ( String, String )
viewOptions =
    [ ( "overview", "Overview" ), ( "states", "State navigator" ), ( "semantics", "Semantic catalog" )
    , ( "assurance", "Release assurance" ), ( "source", "Source references" ), ( "state", "State detail" ) ]


viewDecoder : Decoder View
viewDecoder =
    D.string |> D.andThen
        (\value ->
            case value of
                "overview" -> D.succeed Overview
                "states" -> D.succeed States
                "semantics" -> D.succeed Semantics
                "assurance" -> D.succeed Assurance
                "source" -> D.succeed Source
                "state" -> D.succeed StateDetail
                _ -> D.fail "Unknown review view."
        )


-- Text fields arrive as strings in the HTMX form parameter envelope.
decoder : Decoder Request
decoder =
    D.map6 Request
        (D.field "document" D.string)
        (D.field "view" viewDecoder)
        (D.field "query" D.string)
        (D.field "category" D.string)
        (D.field "selector" D.string)
        (D.field "page" (D.oneOf [ D.int, D.string |> D.andThen (\s -> case String.toInt s of
            Just n -> D.succeed n
            Nothing -> D.fail "Page must be an integer."
        ) ]))
