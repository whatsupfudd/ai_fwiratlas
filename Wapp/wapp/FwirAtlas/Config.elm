module FwirAtlas.Config exposing (appId, apiHost, wsPath, wsUrl)

import Options exposing (RenderOptions)


appId : String
appId =
    "6e88506a-324c-4a12-8b13-291039cdec9c"


-- Deployment placeholder: replace with the EasyWordy API host (including port if needed).
apiHost : String
apiHost =
    "ledna:8885"


wsPath : String
wsPath =
    "/ezwd/stream?sid={sid}"


-- Required by the unchanged, unused MainFrame.defaultB.
-- The active MainFrame.default delegates session handling to easyWordy_v2.js.
wsUrl : RenderOptions -> String
wsUrl options =
    (if options.secureHttp then "wss://" else "ws://") ++ apiHost ++ wsPath
