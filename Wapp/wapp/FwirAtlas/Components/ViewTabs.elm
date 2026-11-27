module FwirAtlas.Components.ViewTabs exposing (view)

import Html.String as H exposing (Html)
import Html.String.Attributes as A


view : Html msg
view =
    H.node "nav" [ A.class "view-tabs", A.attribute "aria-label" "Explorer views" ]
        [ H.node "button" [ A.class "view-tab active", A.attribute "data-view" "map" ]
            [ H.node "svg" [ A.attribute "viewBox" "0 0 24 24", A.attribute "fill" "none", A.attribute "stroke" "currentColor", A.attribute "stroke-width" "1.7" ]
                [ H.node "circle" [ A.attribute "cx" "5", A.attribute "cy" "5", A.attribute "r" "2" ] []
                , H.node "circle" [ A.attribute "cx" "19", A.attribute "cy" "8", A.attribute "r" "2" ] []
                , H.node "circle" [ A.attribute "cx" "10", A.attribute "cy" "19", A.attribute "r" "2" ] []
                , H.node "path" [ A.attribute "d" "M7 5l10 3M6 7l3 10M17.5 9.7l-6.2 7.6" ] []
                ]
            , H.text "Workflow"
            ]
        , H.node "button" [ A.class "view-tab", A.attribute "data-view" "library" ]
            [ H.node "svg" [ A.attribute "viewBox" "0 0 24 24", A.attribute "fill" "none", A.attribute "stroke" "currentColor", A.attribute "stroke-width" "1.7" ]
                [ H.node "rect" [ A.attribute "x" "3", A.attribute "y" "3", A.attribute "width" "8", A.attribute "height" "8", A.attribute "rx" "1" ] []
                , H.node "rect" [ A.attribute "x" "13", A.attribute "y" "3", A.attribute "width" "8", A.attribute "height" "8", A.attribute "rx" "1" ] []
                , H.node "rect" [ A.attribute "x" "3", A.attribute "y" "13", A.attribute "width" "8", A.attribute "height" "8", A.attribute "rx" "1" ] []
                , H.node "rect" [ A.attribute "x" "13", A.attribute "y" "13", A.attribute "width" "8", A.attribute "height" "8", A.attribute "rx" "1" ] []
                ]
            , H.text "Semantics"
            ]
        , H.node "button" [ A.class "view-tab", A.attribute "data-view" "audit" ]
            [ H.node "svg" [ A.attribute "viewBox" "0 0 24 24", A.attribute "fill" "none", A.attribute "stroke" "currentColor", A.attribute "stroke-width" "1.7" ]
                [ H.node "path" [ A.attribute "d" "M12 3L2 20h20L12 3z" ] []
                , H.node "path" [ A.attribute "d" "M12 9v5m0 3v1" ] []
                ]
            , H.text "Assurance "
            , H.node "span" [ A.class "view-count", A.id "auditBadge" ] [ H.text "0" ]
            ]
        , H.node "button" [ A.class "view-tab", A.attribute "data-view" "source" ]
            [ H.node "svg" [ A.attribute "viewBox" "0 0 24 24", A.attribute "fill" "none", A.attribute "stroke" "currentColor", A.attribute "stroke-width" "1.7" ]
                [ H.node "path" [ A.attribute "d" "M6 2h9l4 4v16H6z" ] []
                , H.node "path" [ A.attribute "d" "M15 2v5h4M9 12h7M9 16h7" ] []
                ]
            , H.text "Source"
            ]
        ]
