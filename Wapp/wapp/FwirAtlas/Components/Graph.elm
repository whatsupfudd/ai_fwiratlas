module FwirAtlas.Components.Graph exposing (view)

import Html.String as H exposing (Html)
import Html.String.Attributes as A


view : Html msg
view =
    H.node "div" [ A.id "graphContainer", A.class "graph-container hidden" ]
        [ H.node "svg" [ A.id "graphSVG", A.class "graph-svg", A.attribute "role" "img", A.attribute "aria-label" "Interactive state and transition graph", A.attribute "tabindex" "0" ]
            [ H.node "g" [ A.id "graphRoot" ] []
            ]
        , H.node "div" [ A.class "graph-overlay" ]
            [ H.node "div" [ A.class "graph-label" ]
                [ H.node "strong" [ A.id "graphModeTitle" ] [ H.text "Sequential structure" ]
                , H.node "span" [ A.id "graphModeNote" ] [ H.text "Drag to pan · scroll or pinch to zoom · select a state" ]
                ]
            ]
        , H.node "div" [ A.class "graph-controls" ]
            [ H.node "div" [ A.class "segmented", A.id "graphModeBtns" ]
                [ H.node "button" [ A.id "modeStages", A.class "active" ] [ H.text "Stages" ]
                , H.node "button" [ A.id "modeNetwork" ] [ H.text "Network" ]
                ]
            , H.node "button" [ A.class "ui-btn", A.id "btnTrace", A.attribute "title" "Walk declared branches without executing operations" ] [ H.text "◇ Trace" ]
            , H.node "button" [ A.class "ui-btn", A.id "btnFit", A.attribute "title" "Fit entire workflow into view" ] [ H.text "⊞ Fit" ]
            , H.node "button" [ A.class "ui-btn", A.id "btnFocus", A.attribute "title" "Center on selected state" ] [ H.text "◎ Focus" ]
            ]
        , H.node "div" [ A.class "graph-zoom" ]
            [ H.node "button" [ A.class "ui-btn icon-btn", A.id "btnPlus", A.attribute "aria-label" "Zoom in" ] [ H.text "+" ]
            , H.node "button" [ A.class "ui-btn icon-btn", A.id "btnMinus", A.attribute "aria-label" "Zoom out" ] [ H.text "−" ]
            ]
        , H.node "div" [ A.class "trace-panel hidden", A.id "tracePanel", A.attribute "aria-label" "Structural route trace" ]
            [ H.node "div" [ A.class "trace-top" ]
                [ H.node "span" [ A.class "caps", A.attribute "style" "color:var(--cyan)" ] [ H.text "Route walk" ]
                , H.node "span" [ A.class "mini faint" ] [ H.text "structural only · no guard execution" ]
                , H.node "button" [ A.class "ui-btn", A.id "btnTraceReset" ] [ H.text "↻ Reset" ]
                , H.node "button" [ A.class "ui-btn icon-btn", A.id "btnTraceClose", A.attribute "aria-label" "Close route walk" ] [ H.text "×" ]
                ]
            , H.node "div" [ A.class "trace-steps", A.id "traceSteps" ] []
            , H.node "div" [ A.class "trace-options", A.id "traceOptions" ] []
            ]
        , H.node "div" [ A.class "graph-legend" ]
            [ H.node "span" [ A.class "legend-item" ]
                [ H.node "i" [ A.class "legend-dot" ] []
                , H.text "Capability"
                ]
            , H.node "span" [ A.class "legend-item" ]
                [ H.node "i" [ A.class "legend-dot pure" ] []
                , H.text "Pure"
                ]
            , H.node "span" [ A.class "legend-item" ]
                [ H.node "i" [ A.class "legend-dot fanout" ] []
                , H.text "Fan-out"
                ]
            , H.node "span" [ A.class "legend-item" ]
                [ H.node "i" [ A.class "legend-dot approval" ] []
                , H.text "Approval"
                ]
            , H.node "span" [ A.class "legend-item" ]
                [ H.node "i" [ A.class "legend-dot terminal" ] []
                , H.text "Terminal"
                ]
            ]
        , H.node "div" [ A.class "minimap-box" ]
            [ H.node "div" [ A.class "minimap-head" ] [ H.text "Structure navigator" ]
            , H.node "canvas" [ A.class "minimap", A.id "miniMap", A.attribute "aria-label" "Graph overview; click to pan" ] []
            ]
        , H.node "div" [ A.class "hover-tip hidden", A.id "graphTooltip" ] []
        ]
