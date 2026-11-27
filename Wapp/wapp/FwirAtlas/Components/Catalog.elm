module FwirAtlas.Components.Catalog exposing (view, result, error, render)

import Html.String as H exposing (Html)
import Html.String.Attributes as A
import Html.Htmx as Mx
import Json.Decode as D exposing (Value)
import Json.Encode as E
import FwirAtlas.Domain.Catalog as C exposing (Operation(..), Request)
import FwirAtlas.Domain.Fwir as F


result : List (Html msg) -> Html msg
result children =
    H.section [ A.id "atlas-catalog-result", A.class "atlas-review-result", A.attribute "aria-live" "polite" ] children


error : String -> Html msg
error message =
    result [ H.p [ A.attribute "role" "alert" ] [ H.text message ] ]


hidden : String -> String -> Html msg
hidden name value =
    H.input [ A.type_ "hidden", A.name name, A.value value ] []


field : String -> String -> String -> Html msg
field name label value =
    H.label []
        [ H.text label
        , H.input [ A.name name, A.type_ "text", A.value value, A.attribute "maxlength" (if name == "query" then "500" else "1000") ] [] ]


categoryField : String -> Html msg
categoryField category =
    H.label [] [ H.text "Category"
        , H.node "select" [ A.name "category" ]
            (List.map (\(key, label) -> H.node "option"
                ([ A.value key ] ++ (if key == category then [ A.attribute "selected" "" ] else []))
                [ H.text label ]) F.categories)
        ]


-- Values are submitted as form fields, not interpolated into hx-vals JSON.
-- Exactly eight fields per form; each editable field replaces its hidden version.
form : Operation -> String -> Request -> List String -> Html msg
form op label r edit =
    let
        optional name description value =
            if List.member name edit then field name description value else hidden name value
        cat = if List.member "category" edit then categoryField r.category else hidden "category" r.category
    in
    H.form
        (Mx.invokeWithSwap "#atlas-catalog-result" (C.actionName op) []
            [ A.class "atlas-catalog-form", A.attribute "method" "post", A.attribute "hx-swap" "outerHTML" ])
        [ H.div [ A.class "atlas-catalog-fields" ]
            [ optional "workflow" "Workflow UUID" r.workflow
            , optional "revision" "Revision UUID" r.revision
            , optional "otherRevision" "Other revision UUID" r.otherRevision
            , optional "query" "Search or severity filter" r.query
            , cat
            , optional "selector" (if op == Definition then "Definition index (zero-based)" else "State identity") r.selector
            , hidden "page" (String.fromInt r.page)
            , hidden "limit" (String.fromInt r.limit)
            ]
        , H.button [ A.type_ "submit", A.class "ui-btn" ] [ H.text label ]
        ]


view : Html msg
view =
    H.section [ A.class "atlas-catalog" ]
        [ H.h3 [] [ H.text "Skills Factory · shared catalog" ]
        , H.p [ A.class "muted" ] [ H.text "Read only. Only deliberately shared revisions are visible. Catalog queries use the server; local files are never submitted by these controls." ]
        , form Catalog "Browse / search" C.empty [ "query" ]
        , H.node "details" []
            [ H.node "summary" [] [ H.text "Open by revision UUID" ]
            , form Open "Open revision" C.empty [ "revision" ] ]
        , result [ H.p [ A.class "muted" ] [ H.text "Browse the catalog to get started." ] ]
        ]


stringAt : List String -> Value -> String
stringAt = F.fieldText


valueAt : List String -> Value -> Value
valueAt = F.fieldValue


itemsAt : List String -> Value -> List Value
itemsAt path value =
    D.decodeValue (D.at path (D.list D.value)) value |> Result.withDefault []


boolAt : List String -> Value -> Bool
boolAt path value =
    D.decodeValue (D.at path D.bool) value |> Result.withDefault False


kv : List ( String, String ) -> Html msg
kv entries =
    H.node "dl" [ A.class "kv" ]
        (List.concatMap (\(key, value) -> [ H.node "dt" [] [ H.text key ], H.node "dd" [] [ H.text value ] ]) entries)


raw : Value -> Html msg
raw value =
    let
        text = E.encode 2 value
    in
    H.node "details" []
        [ H.node "summary" [] [ H.text "Inspect JSON" ]
        , H.pre [ A.class "pre-json" ] [ H.text (String.left 18000 text ++ (if String.length text > 18000 then "\n… preview truncated" else "")) ]
        ]


card : String -> List (Html msg) -> Html msg
card label children =
    H.div [ A.class "review-card" ] (H.h3 [] [ H.text label ] :: children)


pageControls : Operation -> Request -> Value -> Html msg
pageControls op r pageValue =
    H.div [ A.class "atlas-review-actions" ]
        ([ H.span [ A.class "muted" ] [ H.text ("Page " ++ String.fromInt r.page) ] ]
        ++ (if r.page > 1 then [ form op "Previous" { r | page = r.page - 1 } [] ] else [])
        ++ (if boolAt [ "hasMore" ] pageValue then [ form op "Next" { r | page = r.page + 1 } [] ] else []))


revisionControls : Request -> Html msg
revisionControls r =
    let
        blank = C.empty
        base = { blank | revision = r.revision, workflow = r.workflow }
    in
    H.node "details" [ A.attribute "open" "" ]
        [ H.node "summary" [] [ H.text "Explore this revision" ]
        , H.div [ A.class "atlas-review-actions" ]
            [ form Open "Overview" base [], form Document "Load graph document" base []
            , form Topology "Topology JSON" base [], form States "States" base []
            , form Semantics "Semantics" base [], form Assurance "Assurance" base []
            , form Source "Source" base []
            ]
        , H.node "details" []
            [ H.node "summary" [] [ H.text "Search, inspect or compare" ]
            , form States "Search states" base [ "query" ]
            , form StateDetail "Inspect state" base [ "selector" ]
            , form Semantics "Search definitions" base [ "category", "query" ]
            , form Definition "Inspect definition" base [ "category", "selector" ]
            , form Assurance "Filter recorded issues" base [ "query" ]
            , form Compare "Compare with another revision" base [ "otherRevision" ]
            , form Revisions "Browse revision history" base []
            ]
        ]


catalogRow : Value -> Html msg
catalogRow v =
    let
        workflow = stringAt [ "workflow" ] v
        revision = stringAt [ "revision" ] v
        blank = C.empty
        base = { blank | workflow = workflow, revision = revision }
        label = stringAt [ "title" ] v
    in
    card (if label == "" then "Revision " ++ stringAt [ "revisionNo" ] v else label)
        [ kv [ ( "Workflow UUID", workflow ), ( "Revision UUID", revision )
             , ( "Revision", stringAt [ "revisionNo" ] v ), ( "Status", stringAt [ "status" ] v ) ]
        , H.div [ A.class "atlas-review-actions" ]
            [ form Open "Inspect" base [], form Revisions "History" base [] ] ]


render : Operation -> Request -> Value -> Html msg
render op req data =
    let
        v = valueAt [ "result" ] data
        base = { req | revision = stringAt [ "revision" ] data, workflow = stringAt [ "workflow" ] data }
        list path renderer value =
            let rows = itemsAt path value in
            if List.isEmpty rows then [ H.p [ A.class "muted" ] [ H.text "No matching items." ] ] else List.map renderer rows
        stateRow item =
            card (stringAt [ "label" ] item)
                [ kv [ ( "Identity", stringAt [ "identity" ] item ), ( "Kind", stringAt [ "kind" ] item ), ( "Stage", stringAt [ "phase" ] item ) ]
                , form StateDetail "Inspect state" { base | selector = stringAt [ "identity" ] item, page = 1 } [] ]
        definitionRow item =
            card (stringAt [ "name" ] item)
                [ H.p [] [ H.text (stringAt [ "summary" ] item) ]
                , form Definition "Inspect definition" { base | selector = stringAt [ "index" ] item, page = 1 } [] ]
        issueRow item =
            card (stringAt [ "code" ] item ++ " · " ++ stringAt [ "severity" ] item)
                [ H.p [] [ H.text (stringAt [ "message" ] item) ], raw item ]
        lineRow item =
            H.div [ A.class "source-line" ]
                [ H.span [ A.class "num" ] [ H.text (stringAt [ "line" ] item) ]
                , H.span [ A.class "txt" ] [ H.text (stringAt [ "text" ] item) ] ]
        controls =
            if List.member op [ Catalog, Revisions, Compare ] then [] else
                [ kv [ ( "Revision UUID", base.revision ), ( "Artifact SHA-256", stringAt [ "sha256" ] data ) ], revisionControls base ]
        content =
            case op of
                Catalog -> list [ "items" ] catalogRow data ++ [ pageControls op req data ]
                Revisions -> list [ "items" ] catalogRow data ++ [ pageControls op req data ]
                Open -> [ kv (List.map (\k -> (k, stringAt [ k ] v)) [ "title", "schema", "status", "initial", "stateCount", "routeCount", "gotoCount", "missingGotoCount", "issueCount", "blockerCount", "recordedReleaseEligible" ]), raw v ]
                States -> list [ "items" ] stateRow v ++ [ pageControls op base v ]
                StateDetail -> [ raw (valueAt [ "declaration" ] v), H.h4 [] [ H.text "Outgoing routes" ], raw (valueAt [ "outgoing" ] v), H.h4 [] [ H.text "Inbound states" ] ] ++ list [ "incoming", "items" ] stateRow v ++ [ pageControls op base (if boolAt [ "hasMore" ] (valueAt [ "incoming" ] v) then valueAt [ "incoming" ] v else valueAt [ "outgoing" ] v) ]
                Semantics -> list [ "items" ] definitionRow v ++ [ pageControls op base v ]
                Definition -> [ H.h4 [] [ H.text (stringAt [ "name" ] v) ], raw (valueAt [ "declaration" ] v) ]
                Assurance -> [ kv [ ( "Recorded release eligible", stringAt [ "recordedReleaseEligible" ] v ), ( "Blockers", stringAt [ "blockers" ] v ) ] ] ++ list [ "issues", "items" ] issueRow v ++ [ pageControls op base (valueAt [ "issues" ] v) ]
                Source -> [ kv [ ( "Source hash status", stringAt [ "hashStatus" ] v ), ( "Attachment SHA-256", stringAt [ "attachmentSha256" ] v ) ], raw (valueAt [ "source" ] v), raw (valueAt [ "sections" ] v), H.div [ A.class "source-lines" ] (List.map lineRow (itemsAt [ "lines", "items" ] v)), pageControls op base (if boolAt [ "hasMore" ] (valueAt [ "lines" ] v) then valueAt [ "lines" ] v else valueAt [ "sections" ] v) ]
                Compare -> [ H.p [] [ H.text "Structural JSON comparison, not semantic equivalence or compiler validation." ], raw v, pageControls op req (valueAt [ "stateChanges" ] v), form Open "Return to base revision" req [] ]
                Topology -> [ H.p [] [ H.text "This projection includes all declared routes, including non-goto targets. It does not execute them." ], raw v ]
                Document -> [ H.p [] [ H.text "Load this stored revision into the existing browser graph explorer. This does not upload local content." ], H.node "textarea" [ A.id "atlas-catalog-document", A.attribute "readonly" "", A.attribute "rows" "5", A.attribute "aria-label" "Stored FWIR JSON" ] [ H.text (stringAt [ "document" ] v) ], H.button [ A.type_ "button", A.class "ui-btn primary", A.attribute "data-atlas-load-revision" base.revision ] [ H.text "Load into explorer" ] ]
    in
    result (H.h3 [] [ H.text (C.title op) ] :: controls ++ content)
