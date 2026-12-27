/*
 * Deletes all props of a patient and gives the uniform its own textures back.
 *
 * Arguments:
 * 0: Key in katvis_main_patients <STRING>
 */
params ["_key"];

private _patient = katvis_main_patients deleteAt _key;
if (isNil "_patient") exitWith {};
_patient params ["_unit", "_props", "_hoses"];
[_unit, _key, []] call katvis_main_fnc_setStains;
{deleteVehicle (_y select 0)} forEach _props;
{{deleteVehicle _x} forEach (_y select 0)} forEach _hoses;
