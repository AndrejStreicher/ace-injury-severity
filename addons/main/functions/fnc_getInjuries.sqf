/*
 * Returns what shows how badly a unit is hurt: the stains on its uniform and the pool of blood below it.
 *
 * Source: ACE's wounds, body part -> [[class * 10 + size, amount, bleeding, damage], ...], in
 * ace_medical_openWounds, _bandagedWounds and _stitchedWounds. ACE and KAT send all three to every client.
 * ace_medical_bodyPartDamage is not used: it includes bruises, and KAT's full body stitching changes it only
 * on the medic's client.
 *
 * Severity, one step for the whole body: every body part gets the sum of amount * damage * weight of the wound
 * class (katvis_main_woundClasses), times the weight of the part (katvis_main_partWeights: head and torso count
 * more). The step is the higher one of
 *   all parts together (katvis_main_stepsTotal), so that many small wounds add up
 *   the worst part alone (katvis_main_stepsWorst), so that one very bad wound is enough
 * Somebody who still bleeds and has lost much blood (ace_medical_hemorrhage) is at least severe.
 *
 * Kind:
 *   blood: gunshots, stabs, falls
 *   blast: with soot and burnt spots. ACE does not store what caused a wound, so this is concluded: fragment
 *          wounds (cuts, punctures, avulsions) on three or more body parts that clearly outnumber the rest, or
 *          wounds on five or more, as from a close grenade. Not when they come with the abrasions, crushes and
 *          lacerations of a crash. Also severe burns together with severe wounds
 *   burn:  mostly soot, when burns outweigh the wounds
 *
 * Treatment: blood is fresh while anything still bleeds, then it is dried. It covers as much as before, as bandages
 * do not clean clothes. Stitched wounds count half. A full heal empties all three variables, and with them everything.
 *
 * Pool of blood: only under someone unconscious or dead who lies still, larger the more the open wounds bleed, and
 * at least a small one from step 2 on. Once nothing bleeds, a small dried one is left of it. Burns alone give none. fnc_placePool hides it where it would
 * not fit.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Close enough for the pool <BOOL>
 *
 * Return Value:
 * 0: Stains, [] for none: [step 1 to 3, dried, kind, variation, [[area in katvis_main_stainAreas, step of the part], ...]] <ARRAY>
 * 1: Id of the pool, "" for none <STRING>
 */
params ["_unit", "_detail"];

private _lists = [
    _unit getVariable ["ace_medical_openWounds", createHashMap],
    _unit getVariable ["ace_medical_bandagedWounds", createHashMap],
    _unit getVariable ["ace_medical_stitchedWounds", createHashMap]
];
_lists params ["_open", "_bandaged", "_stitched"];
if (count _open == 0 && {count _bandaged == 0} && {count _stitched == 0}) exitWith {[[], ""]};

// The ids of the wound classes depend on the loaded mods, but are the same on all clients
if (isNil "katvis_main_woundTypes") then {
    katvis_main_woundTypes = (missionNamespace getVariable ["ace_medical_damage_woundClassNames", []]) apply {
        katvis_main_woundClasses getOrDefault [toLowerANSI _x, ["bullet", 1]]
    };
};

private _parts = [];
private _fragments = 0;
private _bullets = 0;
private _crash = 0;
private _woundedParts = 0;
private _fragmentParts = 0;
private _bloodTotal = 0;
private _burnTotal = 0;
private _freshTotal = 0;
private _bleedingTotal = 0;
{
    private _part = _x;
    private _blood = 0;
    private _burn = 0;
    private _stitches = 0;
    private _hasFragments = false;
    {
        private _isOpen = _forEachIndex == 0;
        private _isStitched = _forEachIndex == 2;
        {
            // KAT's EACA drops the class when it adds to a stitched wound: [amount, bleeding, damage]
            private _wound = if (_x isEqualTypeArray [0, 0, 0]) then {[-1] + _x} else {_x};
            if !(_wound isEqualTypeParams [0, 0, 0, 0]) then {continue};
            _wound params ["_class", "_amount", "_bleeding", "_damage"];
            if (_amount <= 0.01) then {
                // ACE leaves an open wound with amount 0 when it is bandaged. Without its setting for reopening
                // wounds that is all that is left of it, and how many there were is lost
                if (!_isOpen || {[_bandaged, _stitched] findIf {
                    (_x getOrDefault [_part, []]) findIf {count _x < 4 || {_x select 0 == _class}} > -1
                } > -1}) then {continue};
                _amount = 1;
                _bleeding = 0;
            };
            (if (_class < 0) then {["unknown", 1]} else {
                katvis_main_woundTypes param [floor (_class / 10), ["bullet", 1]]
            }) params ["_type", "_weight"];
            private _score = _amount * _damage * _weight;
            if (_type == "burn") then {_burn = _burn + _score} else {
                _blood = _blood + _score;
                if (_isStitched) then {_stitches = _stitches + _score};
                if (_type == "fragment") then {
                    _fragments = _fragments + _amount;
                    _hasFragments = true;
                };
                if (_type == "bullet") then {_bullets = _bullets + _amount};
                if (_type == "crash") then {_crash = _crash + _amount};
                // Not from chemical burns, which weep
                if (_isOpen && {_bleeding > 0}) then {
                    _freshTotal = _freshTotal + _score;
                    _bleedingTotal = _bleedingTotal + _amount * _bleeding;
                };
            };
        } forEach (_x getOrDefault [_part, []]);
    } forEach _lists;

    if (_hasFragments) then {_fragmentParts = _fragmentParts + 1};
    if (_blood >= 0.05) then {_woundedParts = _woundedParts + 1};
    if (_stitches > 0) then {_blood = (_blood - 0.5 * _stitches) max (_blood min 0.05)};
    private _weight = katvis_main_partWeights select _forEachIndex;
    _bloodTotal = _bloodTotal + _blood * _weight;
    _burnTotal = _burnTotal + _burn * _weight;
    _parts pushBack ((_blood + _burn) * _weight);
} forEach ["head", "body", "leftarm", "rightarm", "leftleg", "rightleg"];

private _total = _bloodTotal + _burnTotal;
if (_total < 0.05) exitWith {[[], ""]};

private _worst = selectMax _parts;
private _step = ({_total >= _x} count katvis_main_stepsTotal) max ({_worst >= _x} count katvis_main_stepsWorst);
private _dry = _freshTotal < 0.05;
private _hemorrhage = _unit getVariable ["ace_medical_hemorrhage", 0];
if (!_dry && {_hemorrhage > 1}) then {_step = _step max 2};

private _isBlast = _fragments > 2 * _crash && {_woundedParts > 4 || {_fragmentParts > 2 && {_fragments >= 2 * _bullets}}};
private _kind = switch (true) do {
    case (_burnTotal > _bloodTotal): {"burn"};
    case (_isBlast || {_burnTotal >= 1}): {"blast"};
    default {"blood"};
};

// The same on every client. Without a network id, as in singleplayer, any number that stays the same will do
private _netId = netId _unit;
if (_netId in ["", "0:0"]) then {_netId = hashValue _unit};
private _seed = 0;
{_seed = (_seed * 31 + _x) % 9973} forEach (toArray _netId);
private _variation = floor (_seed / 5) % 3; // few, so that units can share a texture

private _areas = [];
{
    private _score = _x;
    private _level = {_score >= _x} count katvis_main_stepsWorst;
    if (_level > 0) then {_areas pushBack [_forEachIndex, _level]};
} forEach _parts;
// A vest stays clean and hides the torso
if (vest _unit != "") then {
    private _level = {_parts select 1 >= _x} count katvis_main_stepsWorst;
    if (_level > 0) then {_areas append [[6, _level], [7, _level]]};
};

private _pool = "";
if (_detail && {_bloodTotal >= 0.05} && {!alive _unit || {_unit getVariable ["ACE_isUnconscious", false] && {_hemorrhage > 0}}}) then {
    private _size = parseNumber (_step > 1);
    if (!_dry) then {_size = _size max ({_bleedingTotal >= _x} count [0.04, 0.2, 0.45])};
    private _type = ["bloodPoolNew", "bloodPoolOld"] select _dry;
    if (_size > 0 && {[_unit] call katvis_main_fnc_isLyingStill}) then {
        _pool = format ["%1_%2_%3", _type, _size, _variation];
    };
};

[[_step, _dry, _kind, _variation, _areas], _pool]
