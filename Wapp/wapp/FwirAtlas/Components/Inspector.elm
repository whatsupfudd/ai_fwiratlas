module FwirAtlas.Components.Inspector exposing (view)

import Html.String as H exposing (Html)
import Html.String.Attributes as A


view : Html msg
view =
    H.node "aside" [ A.class "right-panel", A.id "rightPanel", A.attribute "aria-label" "Semantic inspector" ]
        [ H.node "div" [ A.class "inspector-head" ]
            [ H.node "div" [ A.class "inspector-heading" ] [ H.text "Semantic inspector" ]
            , H.node "div" [ A.attribute "style" "display:flex;gap:6px" ]
                [ H.node "button" [ A.class "ui-btn icon-btn", A.id "btnCopySelection", A.attribute "title" "Copy selected item as JSON", A.attribute "aria-label" "Copy selected item" ] [ H.text "⧉" ]
                , H.node "button" [ A.class "ui-btn icon-btn mobile-inspector-close", A.id "btnCloseInspector", A.attribute "title" "Close inspector", A.attribute "aria-label" "Close inspector" ] [ H.text "×" ]
                ]
            ]
        , H.node "div" [ A.class "inspector-scroll", A.id "inspectorBody" ]
            [ H.node "div" [ A.class "empty-detail" ]
                [ H.node "div" [ A.class "orbit-icon" ] [ H.text "✧" ]
                , H.node "strong" [ A.attribute "style" "color:var(--text)" ] [ H.text "Nothing selected" ]
                , H.node "span" [] [ H.text "Select any state, connection, capability, policy, issue or source section to inspect its meaning, provenance and raw definition." ]
                ]
            ]
        ]
