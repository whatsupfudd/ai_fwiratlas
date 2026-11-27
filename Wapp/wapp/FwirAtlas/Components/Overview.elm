module FwirAtlas.Components.Overview exposing (view)

import Html.String as H exposing (Html)
import Html.String.Attributes as A


view : Html msg
view =
    H.node "section" [ A.class "overview-bar", A.attribute "aria-label" "Workflow summary" ]
        [ H.node "div" [ A.class "title-cell" ]
            [ H.node "div" [ A.class "eyebrow" ]
                [ H.node "span" [ A.id "recordStatus" ] [ H.text "AWAITING DOCUMENT" ]
                , H.node "span" [ A.id "versionLabel", A.class "pill" ] [ H.text "FWIR 0.1" ]
                ]
            , H.node "h1" [ A.id "workflowTitle" ] [ H.text "A clearer view of a workflow" ]
            , H.node "div" [ A.class "subtitle", A.id "workflowSubtitle" ] [ H.text "Import a .json file to inspect its states, logic, evidence and risks" ]
            ]
        , stat "statStates" "States" "machine topology" (Just "statStateSub")
        , stat "statRoutes" "Routes" "explicit transitions" Nothing
        , stat "statCaps" "Capabilities" "declared operations" Nothing
        , stat "statPolicies" "Policies" "operating constraints" Nothing
        , stat "statBlockers" "Blockers" "recorded publication gaps" Nothing
        ]


stat : String -> String -> String -> Maybe String -> Html msg
stat ident label subtitle subtitleId =
    H.div [ A.class "stat" ]
        [ H.node "strong" [ A.id ident ] [ H.text "—" ]
        , H.span [ A.class "key" ] [ H.text label ]
        , H.span (A.class "subkey" :: (Maybe.map (\value -> [ A.id value ]) subtitleId |> Maybe.withDefault [])) [ H.text subtitle ]
        ]
