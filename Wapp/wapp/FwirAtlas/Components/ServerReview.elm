module FwirAtlas.Components.ServerReview exposing (view, result, help)

import Html.String as H exposing (Html)
import Html.String.Attributes as A
import Html.Htmx as Mx
import FwirAtlas.Domain.Review as Review
import FwirAtlas.Domain.Fwir as Fwir
import FwirAtlas.Components.Catalog as Catalog


button : String -> String -> Html msg
button ident label =
    H.button [ A.type_ "button", A.id ident, A.class "ui-btn" ] [ H.text label ]


select : String -> String -> List ( String, String ) -> Html msg
select label name choices =
    H.label []
        [ H.text label
        , H.node "select" [ A.name name ]
            (List.map (\( value, title ) -> H.node "option" [ A.value value ] [ H.text title ]) choices)
        ]


field : String -> String -> String -> Html msg
field label name placeholder =
    H.label [] [ H.text label, H.input [ A.name name, A.type_ "text", A.attribute "placeholder" placeholder ] [] ]


view : Html msg
view =
    H.div [ A.id "atlas-server-review", A.class "atlas-review", A.attribute "hidden" "", A.attribute "role" "region", A.attribute "aria-label" "Optional Fuddle server review" ]
        [ H.div [ A.class "atlas-review-actions" ]
            [ H.h2 [] [ H.text "Catalog & server review" ], button "atlas-review-close" "Close" ]
        , Catalog.view
        , H.h3 [] [ H.text "Optional stateless review" ]
        , H.p [] [ H.text "Local exploration never submits the imported document. This separate review sends the JSON below to EasyWordy only when you choose Send to server. Do not submit confidential content unless the deployment is approved for it. Source Markdown is not sent." ]
        , H.div [ A.class "atlas-review-actions" ]
            [ button "atlas-review-use-local" "Use loaded JSON locally"
            , button "atlas-review-clear" "Clear input"
            , H.button (Mx.invokeWithSwap "#atlas-server-result" "atlasReviewHelp" [] [ A.type_ "button", A.class "ui-btn", A.attribute "hx-swap" "outerHTML" ]) [ H.text "Server help" ]
            ]
        , H.form
            (Mx.invokeWithSwap "#atlas-server-result" "atlasReview" []
                [ A.id "atlas-review-form", A.attribute "method" "post", A.attribute "hx-swap" "outerHTML" ])
            [ H.label []
                [ H.text "FWIR JSON (256 Ki characters maximum)"
                , H.node "textarea" [ A.id "atlas-review-json", A.name "document", A.attribute "required" "", A.attribute "maxlength" "262144", A.attribute "rows" "5", A.attribute "spellcheck" "false" ] []
                ]
            , H.div [ A.class "atlas-review-fields" ]
                [ select "View" "view" Review.viewOptions
                , select "Semantic category" "category" Fwir.categories
                , field "Search / filter" "query" "Text, control, or severity"
                , field "State identity (state detail)" "selector" "Exact identity"
                , H.label [] [ H.text "Page (50 items)", H.input [ A.name "page", A.type_ "number", A.value "1", A.attribute "min" "1", A.attribute "max" "120", A.attribute "required" "" ] [] ]
                ]
            , H.button [ A.type_ "submit", A.class "ui-btn primary" ] [ H.text "Send to server & render" ]
            ]
        , result [ H.p [ A.class "muted" ] [ H.text "No server review requested." ] ]
        ]


result : List (Html msg) -> Html msg
result children =
    H.section [ A.id "atlas-server-result", A.class "atlas-review-result", A.attribute "aria-live" "polite" ] children


help : Html msg
help =
    result
        [ H.h3 [] [ H.text "Server-side FWIR inspection" ]
        , H.p [] [ H.text "Choose Overview, States, Semantics, Assurance, Source, or State detail. State detail uses the exact state identity. Search matches declaration text; States also accepts control, and Assurance accepts blocking or warning. Change the page number and submit again to page results." ]
        , H.p [] [ H.text "This is a read-only projection of a supplied FWIR specimen, not compiler validation. Release eligibility is the value declared by the document. Source references are not verified against Markdown in server mode." ]
        ]
