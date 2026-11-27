module FwirAtlas.Actions.Catalog exposing (registrations)

import FunctionRouter as Router
import Json.Decode as D
import FwirAtlas.Domain.Catalog as C
import FwirAtlas.Components.Catalog as Ui


invoke : C.Operation -> Router.DynInvokeFct msg
invoke op _ raw =
    case D.decodeValue (Router.formParamsP C.decoder) raw of
        Err _ -> Router.Forward [ Ui.error "Invalid catalog form parameters." ]
        Ok request ->
            Router.ExecNative
                { package = "skills.atlas"
                , action = C.nativeName op
                , rcpt = "loaded"
                , params = C.encode request
                }


loaded : C.Operation -> Router.CompContinuation msg
loaded op _ raw =
    Router.Forward
        [ case D.decodeValue (Router.resultParser C.responseDecoder) raw of
            Ok (C.Accepted request data) -> Ui.render op request data
            Ok (C.Rejected message) -> Ui.error message
            Err _ -> Ui.error "Unexpected Native result envelope. Check the EasyWordy / Fuddle library revision."
        ]


registrations : List ( String, Router.DynInvokeFct msg, List ( String, Router.CompContinuation msg ) )
registrations =
    List.map (\op -> ( C.actionName op, invoke op, [ ( "loaded", loaded op ) ] )) C.operations
