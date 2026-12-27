/*
 * Lays a pool of blood on the ground below a unit, or does nothing while the unit is still where it was. Called
 * on every check of a patient (fnc_updateUnit), so the pool follows a body that slid, fell or was moved.
 *
 * The pool is flat, so it gets smaller on uneven ground, and is hidden on steep ground and in the sea.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Prop id, "bloodPool<New or Old>_<size>_<variation>" <STRING>
 * 2: [pool, where the body was when it was placed, [] if it was not] <ARRAY>
 */
params ["_unit", "_id", "_entry"];
_entry params ["_pool", "_before"];

private _body = (
    (_unit modelToWorldVisualWorld (_unit selectionPosition ["spine3", "Memory"]))
    vectorAdd (_unit modelToWorldVisualWorld (_unit selectionPosition ["pelvis", "Memory"]))
) vectorMultiply 0.5;
// Stays where it is while the body only moves slightly
if (_before isNotEqualTo [] && {_body distanceSqr _before < 0.0625}) exitWith {};
_entry set [1, _body];

(_id splitString "_") params ["", "_size", "_variation"];
([_body, _unit, _pool] call katvis_main_fnc_groundSpot) params ["_spot", "_normal"];

private _angle = 137 * parseNumber _variation;
private _dir = [sin _angle, cos _angle, 0];
_dir = vectorNormalized (_dir vectorDiff (_normal vectorMultiply (_dir vectorDotProduct _normal)));
private _side = _dir vectorCrossProduct _normal;

// The largest size whose edge lies on the ground on all sides
private _scales = [0.6, 0.85, 1.2] select [0, parseNumber _size]; // half the width in metres
reverse _scales;
private _index = -1;
// In the sea, but not on a pier or ship above it. Steeper than about 30 degrees, blood would run off
if (_normal select 2 > 0.86 && {!(surfaceIsWater _spot && {_spot select 2 < 0.3})}) then {
    _index = _scales findIf {
        private _radius = _x * 0.8;
        [_dir, _dir vectorMultiply -1, _side, _side vectorMultiply -1] findIf {
            private _edge = _spot vectorAdd (_x vectorMultiply _radius);
            private _ground = ([_edge, _unit, _pool] call katvis_main_fnc_groundSpot) select 0;
            abs ((_ground vectorDiff _spot) vectorDotProduct _normal) > 0.05
        } < 0
    };
};

private _hidden = _index < 0;
if (isObjectHidden _pool isNotEqualTo _hidden) then {_pool hideObject _hidden};
if (_hidden) exitWith {};
_pool setPosWorld (_spot vectorAdd (_normal vectorMultiply 0.012)); // above the ground, against flickering
_pool setVectorDirAndUp [_dir, _normal];
_pool setObjectScale (_scales select _index);
