module FwirAtlas.Components.Workspace exposing (view)

import Html.String as H exposing (Html)
import Html.String.Attributes as A
import FwirAtlas.Components.Navigator as Navigator
import FwirAtlas.Components.ViewTabs as ViewTabs
import FwirAtlas.Components.Graph as Graph
import FwirAtlas.Components.EmptyState as EmptyState
import FwirAtlas.Components.Inspector as Inspector


view : Html msg
view =
    H.node "main" [ A.class "workspace" ]
        [ Navigator.view
        , H.section [ A.class "center-panel", A.attribute "aria-label" "Workflow visualization" ]
            [ ViewTabs.view
            , H.div [ A.class "view-content", A.id "mainContent" ]
                [ Graph.view
                , H.div [ A.id "dataView", A.class "content-scroller hidden" ] []
                , EmptyState.view
                ]
            ]
        , Inspector.view
        ]
