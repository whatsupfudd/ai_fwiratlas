module BuildPage exposing (main)

import Dict as D
import Html.StaticRender as Static
import RootLayout
import FwirAtlas.MainFrame as MainFrame
import FwirAtlas.Pages.Atlas as Atlas


main =
    Static.run <| D.fromList
        [ ( "atlas", Static.FullPage (\options -> RootLayout.default options (MainFrame.default options (Atlas.default options))) ) ]
