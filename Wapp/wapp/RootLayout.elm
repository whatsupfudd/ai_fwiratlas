module RootLayout exposing (default)

import Html.String as H exposing (Html)
import Html.String.Attributes as A
import Html.Extra as X
import AppDef exposing (AppDef)
import Options exposing (RenderOptions)

import Fuddle.Locales as L

{-| ReView's direct-HTMX intranet variant of the team's RootLayout.
    The full 0to1,Done reference is included in docs/. In this deployment
    HTMX owns the WebSocket via MainFrame, so do NOT simultaneously load the
    session-managed easyWordy_v2.js connector.
-}
defaultB : RenderOptions -> (List (Html msg), List (Html msg), AppDef) -> Html msg
defaultB rtOpts (children, scripts, appDef) =
    X.html [ A.lang rtOpts.locale, A.attribute "data-theme" "dark" ]
        [ X.head []
            ([ X.title [] [ H.text appDef.title ]
             , X.meta [ X.charset "utf-8" ]
             , X.meta [ A.name "viewport", X.content "width=device-width, initial-scale=1" ]
             , X.meta [ A.name "description", X.content appDef.description ]
             ]
             ++ List.map (\url -> X.link [ A.href url, A.rel "stylesheet" ]) appDef.css
             ++ (if appDef.isActive then
                    [ X.script [ A.src "https://unpkg.com/htmx.org@1.9.12/dist/htmx.min.js", X.defer ] ""
                    , X.script [ A.src "https://unpkg.com/htmx.org@1.9.12/dist/ext/ws.js", X.defer ] ""
                    ]
                 else [])
            )
        {- , X.body (Maybe.withDefault [] (Maybe.map (\x -> [ A.class x ]) appDef.bodyClass))
            (children ++ scripts)
          -}
        , bodyR rtOpts appDef children scripts
        ]


default : RenderOptions -> (List (Html msg), List (Html msg), AppDef) -> Html msg
default rtOpts (children, scripts, appDef) =
  X.html [A.lang rtOpts.locale, A.dir (L.directionFor rtOpts.locale), A.class "dark" ] <| [
    headR appDef
    , bodyR rtOpts appDef children scripts
  ]


headR appDef =
  X.head [] <| [
      X.title [] <| L.l appDef.title
    , X.style [ A.attribute "data-emotion" "cl-internal", A.attribute "nonce" "", A.attribute "data-s" ""] []
    , X.meta [ X.name "description", X.content <| L.ls appDef.description ]
    , X.meta [ X.charset "utf-8" ]
    , X.meta [ A.name "viewport", X.content "width=device-width, initial-scale=1" ]
    , X.link [ A.href "https://fonts.googleapis.com", A.rel "preconnect" ]
    , X.link [ A.href "https://fonts.gstatic.com", A.rel "preconnect" ]
    , X.link [ A.href "https://fonts.googleapis.com/css2?family=Inter:wght@300;400;500;600;700;800;900&display=swap", A.rel "stylesheet" ]
    , X.script [ A.src "https://cdn.jsdelivr.net/npm/lucide@0.469.0/dist/umd/lucide.js" ] ""
    -- , X.script [ A.src "https://cdn.tailwindcss.com" ] ""
    ]
    ++
    (List.map (\cssUrl -> X.link [ A.href cssUrl, A.rel "stylesheet", X.async ]) appDef.css)
    ++ (if appDef.isActive then
        [
          X.script [ A.src "https://unpkg.com/htmx.org@1.9.12/dist/htmx.min.js", X.crossOrigin "anonymous", X.defer] ""
        , X.script [ A.src "https://unpkg.com/htmx.org@1.9.12/dist/ext/ws.js", X.crossOrigin "anonymous", X.defer] ""
        ]
      else [])
    ++ case appDef.imports of
         [] -> []
         _ -> [ makeImportMap appDef.imports ]


makeImportMap importList =
 let
   refDefs = List.map (\(label, url) -> "\"" ++ label ++ "\":\"" ++ url ++ "\"") importList
   jsObjDef = "{ \"imports\" : {" ++ String.concat (List.intersperse "," refDefs) ++ " }}"
 in
 X.script [ A.type_ "importmap"] jsObjDef



bodyR rtOpts appDef children scripts =
  let
    bodyClasses = case appDef.bodyClass of
      Nothing -> []
      Just aClass -> [ A.class aClass ]
    runtimeScript = X.script [ A.src (rtOpts.appRoot ++ "/js/easyWordy_v2.js") , A.type_ "module" ] ""

  in
  X.body bodyClasses <| children ++ [ runtimeScript ] ++ scripts
