module DynRoutes exposing (main)

import Dict as D
import FunctionRouter exposing (run)
import FwirAtlas.Actions.Review as Review
import FwirAtlas.Actions.Catalog as Catalog


dynSpecifications =
    [ ( "atlasReview", Review.review, [] )
    , ( "atlasReviewHelp", Review.help, [] )
    ] ++ Catalog.registrations


main =
    let
        functions = D.fromList <| List.map (\( label, action, _ ) -> ( label, action )) dynSpecifications
        continuations = D.fromList <| List.concatMap
            (\( label, _, handlers ) -> List.map (\( recipient, handler ) -> ( label ++ "." ++ recipient, handler )) handlers)
            dynSpecifications
    in
    run ( functions, continuations )
