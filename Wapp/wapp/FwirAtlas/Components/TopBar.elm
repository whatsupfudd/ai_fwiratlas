module FwirAtlas.Components.TopBar exposing (view)

import Html.String as H exposing (Html)
import Html.String.Attributes as A


view : Html msg
view =
    H.node "header" [ A.class "topbar" ]
        [ H.node "button" [ A.attribute "type" "button", A.class "ui-btn icon-btn mobile-menu", A.id "btnLeft", A.attribute "aria-label" "Open workflow index" ] [ H.text "☰" ]
        , H.node "div" [ A.class "brand" ]
            [ H.node "div" [ A.class "brand-glyph" ] [ H.text "F" ]
            , H.node "div" []
                [ H.node "div" [ A.class "brand-name" ]
                    [ H.text "FWIR "
                    , H.node "span" [ A.class "accent" ] [ H.text "ATLAS" ]
                    ]
                , H.node "div" [ A.class "brand-sub" ] [ H.text "Workflow intelligence" ]
                ]
            ]
        , H.node "div" [ A.class "filename", A.id "fileBadge", A.attribute "title" "No workflow loaded" ]
            [ H.node "span" [ A.class "file-dot" ] []
            , H.node "span" [ A.class "truncate mono", A.id "fileName" ] [ H.text "NO WORKFLOW LOADED" ]
            ]
        , H.node "div" [ A.class "top-spacer" ] []
        , H.node "div" [ A.class "top-actions" ]
            [ H.node "button" [ A.class "ui-btn icon-btn", A.id "btnTheme", A.attribute "aria-label" "Toggle light and dark theme", A.attribute "title" "Toggle appearance" ] [ H.text "◐" ]
            , H.node "button" [ A.class "ui-btn", A.id "btnSource", A.attribute "title" "Attach the original SKILL.md file to reveal its lines" ]
                [ H.text "＋ "
                , H.node "span" [ A.class "label-hide" ] [ H.text "Source .md" ]
                ]
            , H.node "button" [ A.class "ui-btn primary", A.id "btnOpen", A.attribute "title" "Load a local FWIR JSON file" ]
                [ H.text "↥ "
                , H.node "span" [ A.class "label-hide" ] [ H.text "Open FWIR" ]
                , H.node "span" [ A.class "label-hide mono" ] [ H.text ".json" ]
                ]
            , H.node "button" [ A.class "ui-btn icon-btn mobile-inspector-close", A.id "btnInspector", A.attribute "aria-label" "Open inspector", A.attribute "title" "Open inspector" ] [ H.text "☷" ]
            , H.node "button" [ A.id "btnServerReview", A.class "ui-btn", A.attribute "type" "button", A.attribute "title" "Shared catalog and optional server-side Fuddle review", A.attribute "aria-label" "Open shared catalog and server review" ] [ H.text "Catalog" ]
            ]
        ]
