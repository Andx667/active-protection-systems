#include "..\script_component.hpp"

/*
 * Author: Yax
 * Checks whether a given APS (Active Protection System) module on a vehicle is currently able to intercept an incoming projectile,
 * verifying range, reload state, traverse/elevation limits relative to the module's mount (turret or hull), and line of sight.
 *
 * Arguments:
 * 0: Vehicle mounting the APS module <OBJECT>
 * 1: APS module data: [name, position, turret ([] = hull), direction, traverseLim, elevateLim, range, magazine, pk, reloadTime, triggersAmmo, lastFiredTime] <ARRAY>
 * 2: Incoming projectile <OBJECT>
 *
 * Return Value:
 * True if the module is able to intercept the projectile right now <BOOLEAN>
 *
 * Example:
 * [_vehicle, _apsModuleData, _projectile] call aps_core_fnc_canIntercept
 *
 * Public: No
 */

params [["_vehicle", objNull, [objNull]], ["_aps", [], [[]]], ["_projectile", objNull, [objNull]]];
_aps params [
    "_name",
    "_position",
    "_turret",
    "_direction",
    "_traverseLim",
    "_elevateLim",
    "_range",
    "_magazine",
    "_pk",
    "_reloadTime",
    "_triggersAmmo",
    "_lastFiredTime"
];

private _apsPosition = _vehicle modelToWorldWorld _position;
private _projectilePosition = getPosASL _projectile;

// logs why the module does not fire when debugging (aps_core_debug), returns false;
// "out of range" is not logged, it repeats every frame while the projectile closes in
private _reject = {
    if (_this != "out of range" && {DEBUG_ENABLED}) then {
        INFO_4("%1 %2: no intercept - %3 (projectile %4 m)",typeOf _vehicle,_name,_this,round (_apsPosition distance _projectilePosition));
    };
    false
};

// out of ammo
if (_vehicle magazineTurretAmmo [_magazine, MAGAZINE_TURRET] <= 0) exitWith { "out of ammo" call _reject };

// out of range
if (_apsPosition distance _projectilePosition > _range) exitWith { "out of range" call _reject };

// reloading
if (_lastFiredTime + _reloadTime > cba_missionTime) exitWith { "reloading" call _reject };

private _elevation = ((_apsPosition vectorFromTo _projectilePosition) call CBA_fnc_vect2Polar) # 2;

// the arc is measured from the vehicle's centre line, not from the launcher: the arcs of side-by-side launchers
// that meet at the front would otherwise leave a blind wedge there, widening as the projectile closes in
private _arcOrigin = _vehicle modelToWorldWorld [0, 0, _position # 2];
private _azimuth = ((_arcOrigin vectorFromTo _projectilePosition) call CBA_fnc_vect2Polar) # 1;

private _mountDirection = (getDir _vehicle);
if (_turret isNotEqualTo []) then {
    private _turretVector = ([_vehicle, _turret] call ace_common_fnc_getTurretDirection) # 1;
    _mountDirection = (_turretVector call CBA_fnc_vect2Polar) # 1;
};

// signed angle between the module's facing and the projectile, -180..180 (wraps across north)
private _offset = ((_azimuth - (_mountDirection + _direction)) % 360 + 540) % 360 - 180;
if (abs _offset >= _traverseLim) exitWith { format ["outside traverse (%1 deg off)", round _offset] call _reject };

if (abs _elevation > _elevateLim) exitWith { format ["outside elevation (%1 deg)", round _elevation] call _reject };

// los check from aps module
private _intersects = lineIntersectsWith [_apsPosition, _projectilePosition, _vehicle, _projectile];
if (_intersects isNotEqualTo []) exitWith { format ["no line of sight (%1)", _intersects apply {typeOf _x}] call _reject };

true
