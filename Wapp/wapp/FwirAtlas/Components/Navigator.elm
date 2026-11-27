module FwirAtlas.Components.Navigator exposing (view)

import Html.String as H exposing (Html)
import Html.String.Attributes as A


view : Html msg
view =
    H.node "aside" [ A.class "left-panel", A.id "leftPanel", A.attribute "aria-label" "Workflow navigator" ]
        [ H.node "div" [ A.class "panel-top" ]
            [ H.node "div" [ A.class "head-row" ]
                [ H.node "div" [ A.class "section-head" ] [ H.text "State navigator" ]
                , H.node "span" [ A.class "pill", A.id "leftCount" ] [ H.text "0 states" ]
                ]
            , H.node "label" [ A.class "search-wrap" ]
                [ H.node "span" [ A.class "faint" ] [ H.text "⌕" ]
                , H.node "input" [ A.id "stateSearch", A.attribute "type" "search", A.attribute "placeholder" "Find state or operation…", A.attribute "aria-label" "Filter states", A.attribute "autocomplete" "off" ] []
                , H.node "span" [ A.class "shortcut" ] [ H.text "/" ]
                ]
            ]
        , H.node "div" [ A.class "left-tools" ]
            [ H.node "div" [ A.class "segmented" ]
                [ H.node "button" [ A.attribute "type" "button", A.class "active", A.id "filterAll" ] [ H.text "All" ]
                , H.node "button" [ A.attribute "type" "button", A.id "filterCritical" ] [ H.text "Control" ]
                ]
            , H.node "span" [ A.class "mini faint", A.id "stateMatchCount" ] []
            ]
        , H.node "div" [ A.class "left-scroll", A.id "stateList" ] []
        ]
