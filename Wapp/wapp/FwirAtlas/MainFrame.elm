module FwirAtlas.MainFrame exposing (default)

import AppDef exposing (AppDef)
import Html.String exposing (..)
import Html.String as H
import Html.String.Attributes exposing (..)
import Html.Htmx as Mx
import Options exposing (RenderOptions)
import FwirAtlas.Config as Cf

{-| Direct adaptation of the team's 0to1,Done MainFrame.
    ReView v1 is restricted to an intranet and has no authentication gate.
    The HTMX WebSocket extension owns the connection in this draft.
-}
defaultB : RenderOptions -> ( List (Html msg), List (Html msg), AppDef ) -> ( List (Html msg), List (Html msg), AppDef )
defaultB options (children, scripts, appDef) =
    ( [ H.div
            [ id "ew-wapp-root"
            , attribute "data-ew-app-id" Cf.appId
            , attribute "data-ew-api-base" ((if options.secureHttp then "https://" else "http://") ++ Cf.apiHost)
            , attribute "data-ew-ws-path" Cf.wsPath
            ]
            [ H.div
                [ id "wsConnector"
                , Mx.hxExt "ws"
                , Mx.wsConnect (Cf.wsUrl options)
                ]
                [ H.div [ id "mainContainer" ] children ]
            ]
      ]
    , scripts
    , appDef
    )


ewApiBase : Bool -> String -> String
ewApiBase isSecure hostURI =
  let
    httpMode = if isSecure then "https" else "http"
  in
  httpMode ++ "://" ++ hostURI


default : RenderOptions -> ( List (Html msg), List (Html msg), AppDef ) -> ( List (Html msg), List (Html msg), AppDef )
default rtOpts (children, scripts, appDef) = (
  [ div
      [ id "ew-wapp-root"
      , attribute "data-ew-app-id" Cf.appId
      , attribute "data-ew-api-base" <| ewApiBase rtOpts.secureHttp Cf.apiHost
      -- Match this to the deployed Servant route.
      , attribute "data-ew-ws-path" "/ezwd/stream?sid={sid}"
      ]
      [ authGate
      -- No hx-ext or ws-connect until authentication.
      , div [ id "wsConnector", attribute "hx-disable" "" ] [ div [ id "mainContainer", attribute "hidden" "" ] children ]
      , authDialog
      ]
    ]
  , scripts
  , appDef
  )


authGate : Html msg
authGate =
    div [ id "wapp-auth-gate", class "wapp-auth-gate" ]
      [ h2 [] [ text "Welcome to 0to1,Done" ]
      , p [] [ text "Sign in to access your relationship workspace." ]
      , button
          [ type_ "button"
          , attribute "data-ew-auth-open" "signin"
          ]
          [ text "Sign in" ]
      , button
          [ type_ "button"
          , attribute "data-ew-auth-open" "signup"
          ]
          [ text "Create account" ]
      ]


authDialog : Html msg
authDialog =
  H.node "dialog"
    [ id "ewAuthDialog"
    , class "ew-auth-dialog"
    , attribute "aria-label" "Account authentication"
    ]
    [ button
        [ type_ "button"
        , attribute "data-ew-auth-close" ""
        , class "ew-auth-close"
        ]
        [ text "Close" ]

    -- Target used by the server-generated auth fragments.
    , div [ id "auth_modal_content", attribute "aria-live" "polite" ] []
    ]