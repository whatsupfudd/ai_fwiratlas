module FwirAtlas.Domain.Catalog exposing
    ( Request, Operation(..), operations, actionName, nativeName, title
    , decoder, encode, empty, responseDecoder, Reply(..) )

import Json.Decode as D exposing (Decoder, Value)
import Json.Encode as E


type Operation
    = Catalog | Revisions | Open | Topology | States | StateDetail
    | Semantics | Definition | Assurance | Source | Compare | Document


operations : List Operation
operations =
    [ Catalog, Revisions, Open, Topology, States, StateDetail
    , Semantics, Definition, Assurance, Source, Compare, Document ]


nativeName : Operation -> String
nativeName op =
    case op of
        Catalog -> "catalog"
        Revisions -> "revisions"
        Open -> "open"
        Topology -> "topology"
        States -> "states"
        StateDetail -> "state"
        Semantics -> "semantics"
        Definition -> "definition"
        Assurance -> "assurance"
        Source -> "source"
        Compare -> "compare"
        Document -> "document"


actionName : Operation -> String
actionName op =
    case op of
        Catalog -> "atlasCatalog"
        Revisions -> "atlasRevisions"
        Open -> "atlasOpen"
        Topology -> "atlasTopology"
        States -> "atlasStates"
        StateDetail -> "atlasState"
        Semantics -> "atlasSemantics"
        Definition -> "atlasDefinition"
        Assurance -> "atlasAssurance"
        Source -> "atlasSource"
        Compare -> "atlasCompare"
        Document -> "atlasDocument"


title : Operation -> String
title op =
    case op of
        Catalog -> "Shared workflows"
        Revisions -> "Shared revisions"
        Open -> "Revision overview"
        Topology -> "Declared topology"
        States -> "State navigator"
        StateDetail -> "State detail"
        Semantics -> "Semantic catalog"
        Definition -> "Semantic definition"
        Assurance -> "Recorded assurance"
        Source -> "Source and provenance"
        Compare -> "Revision comparison"
        Document -> "Open in graph explorer"


type alias Request =
    { workflow : String, revision : String, otherRevision : String
    , query : String, category : String, selector : String
    , page : Int, limit : Int }


empty : Request
empty =
    Request "" "" "" "" "capabilities" "" 1 30


intString : Decoder Int
intString =
    D.oneOf
        [ D.int
        , D.string |> D.andThen (\s ->
            case String.toInt s of
                Just n -> D.succeed n
                Nothing -> D.fail "Invalid integer"
          )
        ]


decoder : Decoder Request
decoder =
    D.map8 Request
        (D.field "workflow" D.string)
        (D.field "revision" D.string)
        (D.field "otherRevision" D.string)
        (D.field "query" D.string)
        (D.field "category" D.string)
        (D.field "selector" D.string)
        (D.field "page" intString)
        (D.field "limit" intString)


encode : Request -> E.Value
encode r =
    E.object
        [ ( "workflow", E.string r.workflow ), ( "revision", E.string r.revision )
        , ( "otherRevision", E.string r.otherRevision ), ( "query", E.string r.query )
        , ( "category", E.string r.category ), ( "selector", E.string r.selector )
        , ( "page", E.int r.page ), ( "limit", E.int r.limit ) ]


type Reply
    = Accepted Request Value
    | Rejected String


responseDecoder : Decoder Reply
responseDecoder =
    D.oneOf
        [ D.field "ok" D.bool |> D.andThen (\ok ->
            if ok then D.map2 Accepted (D.field "request" decoder) (D.field "data" D.value)
            else D.map Rejected (D.field "message" D.string)
          )
        , D.field "msg" D.string |> D.map (\_ -> Rejected "EasyWordy could not complete the Native invocation.")
        ]
