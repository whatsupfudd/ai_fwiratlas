module FwirAtlas.Actions.Review exposing (review, help)

import FunctionRouter as Router
import Json.Decode as D
import FwirAtlas.Domain.Fwir as Fwir
import FwirAtlas.Domain.Review as Request
import FwirAtlas.Components.ReviewResults as Results
import FwirAtlas.Components.ServerReview as ServerReview


review : Router.DynInvokeFct msg
review _ params =
    Router.Forward
        [ case D.decodeValue (Router.formParamsP Request.decoder) params of
            Err _ -> Results.error "Invalid or missing form fields. Check the EasyWordy form parameter envelope."
            Ok request ->
                if String.length request.document > 262144 then
                    Results.error "Document exceeds the 256 Ki character limit for server review."
                else if request.page < 1 || request.page > 120 || String.length request.query > 500 || String.length request.selector > 1000 then
                    Results.error "Invalid page, query or state identity length."
                else
                    case D.decodeString Fwir.decoder request.document of
                        Err _ -> Results.error "Invalid FWIR JSON, missing root.states, or invalid state identities."
                        Ok workflow -> Results.view request workflow
        ]


help : Router.DynInvokeFct msg
help _ _ =
    Router.Forward [ ServerReview.help ]
