module FwirAtlas.Domain.Fwir exposing
    ( Workflow, State, Route, SourceSpan, Issue, Definition
    , decoder, categories, definitions, fieldText, fieldValue, rawText
    , stateById, matches, isBlocking, isControl, phaseRank, phaseLabel
    )

import Dict
import Json.Decode as D exposing (Decoder, Value)
import Json.Encode as E
import Set


type alias SourceSpan =
    { path : String, revision : String, startLine : Int, endLine : Int, derivation : String }


type alias Route =
    { handoff : String, targetKind : String, targetState : String, raw : Value }


type alias State =
    { identity : String, label : String, kind : String, phase : String
    , body : Value, cases : List Value, routes : List Route, provenance : List SourceSpan, raw : Value
    }


type alias Issue =
    { severity : String, code : String, message : String, raw : Value }


type alias Definition =
    { category : String, index : Int, name : String, raw : Value }


type alias Workflow =
    { name : String, title : String, schema : String, status : String, initial : String
    , states : List State, issues : List Issue, releaseEligible : Bool
    , catalog : Dict.Dict String (List Definition), raw : Value
    }


fieldValue : List String -> Value -> Value
fieldValue path value =
    D.decodeValue (D.at path D.value) value |> Result.withDefault E.null


rawText : Value -> String
rawText =
    E.encode 2


textValue : Value -> String
textValue value =
    case D.decodeValue D.string value of
        Ok s ->
            s

        Err _ ->
            if E.encode 0 value == "null" then "" else E.encode 0 value


fieldText : List String -> Value -> String
fieldText path value =
    fieldValue path value |> textValue


textOr : String -> List String -> Value -> String
textOr fallback path value =
    case fieldText path value of
        "" -> fallback
        s -> s


listAt : List String -> Value -> List Value
listAt path value =
    D.decodeValue (D.at path (D.list D.value)) value |> Result.withDefault []


intAt : List String -> Value -> Int
intAt path value =
    D.decodeValue (D.at path D.int) value |> Result.withDefault 0


span : Value -> SourceSpan
span raw =
    { path = fieldText [ "path" ] raw
    , revision = fieldText [ "sourceRevision" ] raw
    , startLine = intAt [ "startLine" ] raw
    , endLine = intAt [ "endLine" ] raw
    , derivation = fieldText [ "derivation" ] raw
    }


route : Value -> Route
route raw =
    let
        target =
            D.decodeValue (D.at [ "control", "target" ] D.value) raw
                |> Result.withDefault (fieldValue [ "target" ] raw)
        stateTg = fieldText [ "state" ] target
    in
    { handoff = fieldText [ "on" ] raw
    , targetKind = textOr (if stateTg == "" then "unknown" else "goto") [ "kind" ] target
    , targetState = stateTg
    , raw = raw
    }


state : Value -> State
state raw =
    let
        identity = fieldText [ "identity" ] raw
    in
    { identity = identity
    , label = textOr identity [ "label" ] raw
    , kind = textOr "unknown" [ "body", "kind" ] raw
    , phase = textOr "unassigned" [ "metadata", "sourceStep" ] raw
    , body = fieldValue [ "body" ] raw
    , cases = listAt [ "cases" ] raw
    , routes = List.map route (listAt [ "routes" ] raw)
    , provenance = List.map span (listAt [ "provenance" ] raw)
    , raw = raw
    }


issue : Value -> Issue
issue raw =
    { severity = String.toLower (textOr "unclassified" [ "severity" ] raw)
    , code = textOr "Unclassified issue" [ "code" ] raw
    , message = textOr "No description" [ "message" ] raw
    , raw = raw
    }


categories : List ( String, String )
categories =
    [ ( "capabilities", "Capabilities" ), ( "policies", "Policies" ), ( "predicates", "Predicates" )
    , ( "invariants", "Invariants" ), ( "knowledge", "Knowledge" ), ( "dependencies", "Dependencies" )
    , ( "schemas", "Data schemas" ), ( "signals", "Signals" ), ( "operations", "Pure operations" )
    , ( "sources", "Data providers" ), ( "batches", "Parallel batches" ), ( "extensions", "Extensions" )
    ]


objectEntries : List String -> Value -> List ( String, Value )
objectEntries path raw =
    D.decodeValue (D.at path (D.keyValuePairs D.value)) raw |> Result.withDefault []


nameFor : String -> Int -> Value -> String
nameFor category index raw =
    let
        fields =
            case category of
                "capabilities" -> [ "alias", "ref" ]
                "sources" -> [ "provider", "id" ]
                "extensions" -> [ "name" ]
                _ -> [ "id", "name", "ref" ]
    in
    fields |> List.map (\key -> fieldText [ key ] raw) |> List.filter ((/=) "")
        |> List.head |> Maybe.withDefault ("Item " ++ String.fromInt (index + 1))


buildCatalog : Value -> Dict.Dict String (List Definition)
buildCatalog raw =
    let
        values category =
            case category of
                "schemas" ->
                    objectEntries [ "schemaCatalog", "$defs" ] raw
                        |> List.map (\( name, value ) -> E.object [ ( "id", E.string name ), ( "definition", value ) ])
                "extensions" ->
                    objectEntries [ "extensions" ] raw
                        |> List.map (\( name, value ) -> E.object [ ( "name", E.string name ), ( "value", value ) ])
                "signals" -> listAt [ "contract", "signalSchemas" ] raw
                "operations" -> listAt [ "pureOperations" ] raw
                "sources" -> listAt [ "extensions", "sourceCatalog" ] raw
                "batches" -> listAt [ "extensions", "parallelBatches" ] raw
                _ -> listAt [ category ] raw
        entry ( category, _ ) =
            ( category, values category |> List.indexedMap (\index value -> Definition category index (nameFor category index value) value) )
    in
    Dict.fromList (List.map entry categories)


decoder : Decoder Workflow
decoder =
    D.value |> D.andThen
        (\raw ->
            case D.decodeValue (D.at [ "root", "states" ] (D.list D.value)) raw of
                Err _ -> D.fail "FWIR specimen must contain root.states as an array."
                Ok values ->
                    let
                        states = List.map state values
                        ids = List.map .identity states
                        name = textOr "unknown" [ "identity", "name" ] raw
                    in
                    if List.length states > 6000 then
                        D.fail "More than 6000 states."
                    else if List.member "" ids || Set.size (Set.fromList ids) /= List.length ids then
                        D.fail "Missing or duplicate state identity."
                    else
                        D.succeed
                            { name = name, title = textOr name [ "identity", "displayName" ] raw
                            , schema = textOr "FWIR" [ "schema" ] raw
                            , status = textOr "unclassified" [ "representationStatus" ] raw
                            , initial = fieldText [ "root", "initial" ] raw
                            , states = states, issues = List.map issue (listAt [ "validation", "issues" ] raw)
                            , releaseEligible = D.decodeValue (D.at [ "validation", "releaseEligible" ] D.bool) raw |> Result.withDefault False
                            , catalog = buildCatalog raw, raw = raw
                            }
        )


definitions : String -> Workflow -> List Definition
definitions category workflow =
    Dict.get category workflow.catalog |> Maybe.withDefault []


stateById : String -> Workflow -> Maybe State
stateById identity workflow =
    List.filter (\s -> s.identity == identity) workflow.states |> List.head


matches : String -> String -> Bool
matches query value =
    String.contains (String.toLower (String.trim query)) (String.toLower value)


isBlocking : Issue -> Bool
isBlocking finding =
    List.member finding.severity [ "blocking", "error", "critical" ]


isControl : State -> Bool
isControl s =
    List.member s.kind [ "approval", "terminal", "fanout" ]
        || List.any (\word -> String.contains word s.identity)
            [ "approve", "reconcile", "fail", "no-data", "decision", "verify", "request", "fallback" ]


phaseRank : String -> Float
phaseRank phase =
    case phase of
        "trigger" -> -2
        "tool-extension" -> 1.2
        "closing" -> 90
        "after-run" -> 91
        "schedule" -> 92
        "unassigned" -> 98
        "termination" -> 99
        _ -> String.toFloat phase |> Maybe.withDefault 95


phaseLabel : String -> String
phaseLabel phase =
    case phase of
        "trigger" -> "Entry & dispatch"
        "tool-extension" -> "Connector extension"
        "closing" -> "Closing actions"
        "after-run" -> "After delivery"
        "schedule" -> "Recurring presets"
        "termination" -> "Terminal outcomes"
        "unassigned" -> "Other"
        _ -> if String.toInt phase /= Nothing then "Step " ++ phase else phase
