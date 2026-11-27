module FwirAtlas.Pages.Atlas exposing (default, body)

import AppDef exposing (AppDef)
import Html.String as H exposing (Html)
import Html.String.Attributes as A
import Html.Extra as X
import Options exposing (RenderOptions)
import FwirAtlas.Components.TopBar as TopBar
import FwirAtlas.Components.Overview as Overview
import FwirAtlas.Components.Workspace as Workspace
import FwirAtlas.Components.StatusBar as StatusBar
import FwirAtlas.Components.ServerReview as ServerReview


default : RenderOptions -> ( List (Html msg), List (Html msg), AppDef )
default options =
    let
        base = AppDef.defaultApp "FWIR Atlas"
        definition =
            { base
                | description = "FWIR Atlas — workflow structure, semantics and assurance explorer."
                , css = [ options.appRoot ++ "/css/atlas.css" ]
                , isActive = True
            }
    in
    ( [ body ]
    , [ X.script [ A.src (options.appRoot ++ "/js/atlas-browser.js"), A.type_ "module" ] "" ]
    , definition
    )


body : Html msg
body =
    H.div [ A.id "fwir-atlas", A.attribute "data-theme" "dark" ]
        [ H.div [ A.class "app", A.id "app" ]
            [ TopBar.view, Overview.view, Workspace.view, StatusBar.view ]
        , H.input [ A.id "jsonInput", A.type_ "file", A.attribute "accept" ".json,application/json", A.attribute "hidden" "" ] []
        , H.input [ A.id "markdownInput", A.type_ "file", A.attribute "accept" ".md,.markdown,.txt,text/plain", A.attribute "hidden" "" ] []
        , H.div [ A.id "dragIndicator", A.class "drag-indicator" ] [ H.text "Drop FWIR JSON or source Markdown" ]
        , H.div [ A.id "toast", A.class "toast", A.attribute "role" "status", A.attribute "aria-live" "polite" ] []
        , ServerReview.view
        ]
