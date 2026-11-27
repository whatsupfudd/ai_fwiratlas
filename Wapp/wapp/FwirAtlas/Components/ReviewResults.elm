module FwirAtlas.Components.ReviewResults exposing (view, error)

import Html.String as H exposing (Html)
import Html.String.Attributes as A
import Json.Decode as D
import Set
import FwirAtlas.Domain.Fwir as F
import FwirAtlas.Domain.Review as R
import FwirAtlas.Components.ServerReview as ServerReview


n : Int -> String
n = String.fromInt


error : String -> Html msg
error message =
    ServerReview.result [ H.h3 [ A.class "accent" ] [ H.text "Review could not be rendered" ], H.p [ A.attribute "role" "alert" ] [ H.text message ] ]


kv : List ( String, String ) -> Html msg
kv pairs =
    H.node "dl" [ A.class "kv" ]
        (pairs |> List.concatMap (\( k, v ) -> [ H.node "dt" [] [ H.text k ], H.node "dd" [] [ H.text v ] ]))


raw : D.Value -> Html msg
raw value =
    let
        text = F.rawText value
    in
    H.node "details" []
        [ H.node "summary" [] [ H.text "Raw definition" ]
        , H.pre [ A.class "pre-json" ] [ H.text (String.left 12000 text ++ (if String.length text > 12000 then "\n… preview truncated" else "")) ]
        ]


card : String -> List (Html msg) -> Html msg
card title children =
    H.div [ A.class "review-card" ] (H.h3 [] [ H.text title ] :: children)


paged : Int -> (a -> Html msg) -> List a -> List (Html msg)
paged page render items =
    let
        start = (page - 1) * 50
        slice = List.take 50 (List.drop start items)
        total = List.length items
    in
    H.p [ A.class "muted" ] [ H.text ("Page " ++ n page ++ " · " ++ n (List.length slice) ++ " shown / " ++ n total ++ " matching") ]
        :: (if List.isEmpty slice then [ H.p [] [ H.text "No items on this page." ] ] else List.map render slice)


stateCard : F.State -> Html msg
stateCard state =
    card state.label
        [ kv [ ( "Identity", state.identity ), ( "Kind", state.kind ), ( "Stage", F.phaseLabel state.phase )
             , ( "Cases", n (List.length state.cases) ), ( "Routes", n (List.length state.routes) ) ]
        , raw state.raw ]


spanCard : F.SourceSpan -> Html msg
spanCard span =
    card (span.path ++ " · lines " ++ n span.startLine ++ "–" ++ n span.endLine)
        [ kv [ ( "Revision", span.revision ), ( "Derivation", span.derivation ) ] ]


routeCard : F.Workflow -> F.State -> F.Route -> Html msg
routeCard workflow state route =
    let
        matchingCases = List.filter (\c -> F.fieldText [ "handoff" ] c == route.handoff) state.cases
        events = matchingCases |> List.map (F.fieldText [ "on" ]) |> String.join ", "
        targetStatus = if route.targetKind == "goto" && F.stateById route.targetState workflow == Nothing then "Unresolved target" else route.targetKind
    in
    card route.handoff
        [ kv [ ( "Case events", events ), ( "Target kind", targetStatus ), ( "Target state", route.targetState ) ]
        , raw route.raw ]


stateDetail : R.Request -> F.Workflow -> List (Html msg)
stateDetail request workflow =
    case F.stateById request.selector workflow of
        Nothing -> [ H.p [] [ H.text "No matching state. Enter the exact state identity." ] ]
        Just state ->
            [ stateCard state
            , H.h3 [] [ H.text "Activity definition" ], raw state.body
            , H.h3 [] [ H.text "Declared cases" ] ]
            ++ paged request.page (\c -> card (F.fieldText [ "on" ] c) [ raw c ]) state.cases
            ++ [ H.h3 [] [ H.text "Outgoing routes" ] ]
            ++ paged request.page (routeCard workflow state) state.routes
            ++ [ H.h3 [] [ H.text "Inbound references" ] ]
            ++ paged request.page (\s -> card s.label [ H.text s.identity ])
                (List.filter (\s -> List.any (\r -> r.targetKind == "goto" && r.targetState == state.identity) s.routes) workflow.states)
            ++ [ H.h3 [] [ H.text "Source provenance (declared)" ] ]
            ++ paged request.page spanCard state.provenance


overview : F.Workflow -> List (Html msg)
overview workflow =
    let
        routes = List.concatMap .routes workflow.states
        edges = List.filter (\r -> r.targetKind == "goto") routes
        phases = Set.fromList (List.map .phase workflow.states) |> Set.size
    in
    [ kv [ ( "Workflow", workflow.name ), ( "Schema", workflow.schema ), ( "Representation status", workflow.status )
         , ( "Initial state", workflow.initial ), ( "States", n (List.length workflow.states) )
         , ( "Structural groups", n phases ), ( "Goto transitions", n (List.length edges) )
         , ( "All declared routes", n (List.length routes) )
         , ( "Capabilities", n (List.length (F.definitions "capabilities" workflow)) )
         , ( "Policies", n (List.length (F.definitions "policies" workflow)) )
         , ( "Recorded blockers", n (List.length (List.filter F.isBlocking workflow.issues)) )
         , ( "Declared release eligible", if workflow.releaseEligible then "Yes" else "No / not declared" ) ]
    , H.h3 [] [ H.text "Contract" ], raw (F.fieldValue [ "contract" ] workflow.raw)
    , H.h3 [] [ H.text "Execution budget" ], raw (F.fieldValue [ "budget" ] workflow.raw) ]


states : R.Request -> F.Workflow -> List (Html msg)
states request workflow =
    let
        query = String.toLower (String.trim request.query)
        matched = List.filter (\s -> if query == "control" then F.isControl s else F.matches query (F.rawText s.raw)) workflow.states
    in
    matched |> List.sortBy (\s -> F.phaseRank s.phase) |> paged request.page stateCard


semantics : R.Request -> F.Workflow -> List (Html msg)
semantics request workflow =
    let
        items = F.definitions request.category workflow |> List.filter (\d -> F.matches request.query (F.rawText d.raw))
    in
    H.p [] [ H.text ("Category: " ++ request.category) ] :: paged request.page (\d -> card d.name [ raw d.raw ]) items


assurance : R.Request -> F.Workflow -> List (Html msg)
assurance request workflow =
    let
        query = String.toLower (String.trim request.query)
        matches issue =
            case query of
                "blocking" -> F.isBlocking issue
                "warning" -> issue.severity == "warning"
                _ -> F.matches query (F.rawText issue.raw)
    in
    [ kv [ ( "Declared release eligibility", if workflow.releaseEligible then "Eligible" else "Not eligible / not declared" )
         , ( "Blocking", n (List.length (List.filter F.isBlocking workflow.issues)) )
         , ( "Warnings", n (List.length (List.filter (\i -> i.severity == "warning") workflow.issues)) )
         , ( "Dependencies", n (List.length (F.definitions "dependencies" workflow)) ) ]
    , H.p [] [ H.text "Recorded issues, not findings independently established by Atlas." ] ]
    ++ paged request.page (\i -> card (i.code ++ " · " ++ i.severity) [ H.p [] [ H.text i.message ], raw i.raw ]) (List.filter matches workflow.issues)
    ++ [ H.h3 [] [ H.text "Dependencies" ] ]
    ++ paged request.page (\d -> card d.name [ raw d.raw ]) (F.definitions "dependencies" workflow)


source : R.Request -> F.Workflow -> List (Html msg)
source request workflow =
    let
        sections = D.decodeValue (D.at [ "provenance", "sourceCoverage" ] (D.list D.value)) workflow.raw |> Result.withDefault []
        matching = List.filter (\s -> F.matches request.query (F.rawText s)) sections
    in
    [ H.p [] [ H.text "Declared line references only. Attach and verify original Markdown in local mode." ]
    , kv [ ( "Source", F.fieldText [ "source", "uploadedFilename" ] workflow.raw )
         , ( "SHA-256 (declared)", F.fieldText [ "source", "sha256" ] workflow.raw )
         , ( "Source lines (declared)", F.fieldText [ "source", "lineCount" ] workflow.raw ) ] ]
    ++ paged request.page (\s -> card (F.fieldText [ "section" ] s) [ raw s ]) matching


view : R.Request -> F.Workflow -> Html msg
view request workflow =
    ServerReview.result
        ( H.h2 [] [ H.text workflow.title ]
        :: H.p [ A.class "muted" ] [ H.text "Server-rendered projection · read only · not compiler validation" ]
        :: (case request.view of
                R.Overview -> overview workflow
                R.States -> states request workflow
                R.Semantics -> semantics request workflow
                R.Assurance -> assurance request workflow
                R.Source -> source request workflow
                R.StateDetail -> stateDetail request workflow
           )
        )
