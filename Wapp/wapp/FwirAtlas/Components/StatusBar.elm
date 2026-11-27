module FwirAtlas.Components.StatusBar exposing (view)

import Html.String as H exposing (Html)
import Html.String.Attributes as A


view : Html msg
view =
    H.node "footer" [ A.class "statusbar" ]
        [ H.node "div" [ A.class "status-left" ]
            [ H.node "span" [ A.class "status-item" ]
                [ H.node "i" [ A.class "status-dot", A.id "statusDot" ] []
                , H.node "span" [ A.id "statusMessage" ] [ H.text "Document exploration · local only" ]
                ]
            , H.node "span" [ A.class "status-item", A.id "stateHint" ] [ H.text "Import a workflow to begin" ]
            ]
        , H.node "div" [ A.class "status-right" ]
            [ H.node "span" [] [ H.text "FLOW / SEMANTICS / ASSURANCE / SOURCE" ]
            , H.node "span" [ A.class "status-item" ] [ H.text "FWIR ATLAS · WAPP" ]
            ]
        ]
