module FwirAtlas.Components.EmptyState exposing (view)

import Html.String as H exposing (Html)
import Html.String.Attributes as A


view : Html msg
view =
    H.node "div" [ A.id "emptyState", A.class "empty-state" ]
        [ H.node "div" [ A.class "empty-inner" ]
            [ H.node "div" [ A.class "empty-mark" ] [ H.text "⌘" ]
            , H.node "div" [ A.class "eyebrow", A.attribute "style" "justify-content:center;margin-bottom:10px" ] [ H.text "STRUCTURE · EVIDENCE · EXECUTION" ]
            , H.node "h2" [] [ H.text "See the system behind the skill." ]
            , H.node "p" [] [ H.text "Reveal the complete control-flow map, trace every branch back to source Markdown, and inspect policies, capabilities, and publication blockers—without reading a wall of JSON." ]
            , H.node "button" [ A.id "btnOpenEmpty", A.class "ui-btn primary", A.attribute "style" "font-size:13px;padding:12px 18px" ] [ H.text "↥ Import a FWIR .json file" ]
            , H.node "div" [ A.class "drop-hint" ] [ H.text "Or drag & drop a file into Atlas · local exploration does not transmit document content." ]
            ]
        ]
