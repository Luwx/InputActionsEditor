// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'gesture_entry.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$GestureEntry {





@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GestureEntry);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'GestureEntry()';
}


}

/// @nodoc
class $GestureEntryCopyWith<$Res>  {
$GestureEntryCopyWith(GestureEntry _, $Res Function(GestureEntry) __);
}


/// Adds pattern-matching-related methods to [GestureEntry].
extension GestureEntryPatterns on GestureEntry {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( SingleGesture value)?  single,TResult Function( GestureGroup value)?  group,required TResult orElse(),}){
final _that = this;
switch (_that) {
case SingleGesture() when single != null:
return single(_that);case GestureGroup() when group != null:
return group(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( SingleGesture value)  single,required TResult Function( GestureGroup value)  group,}){
final _that = this;
switch (_that) {
case SingleGesture():
return single(_that);case GestureGroup():
return group(_that);}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( SingleGesture value)?  single,TResult? Function( GestureGroup value)?  group,}){
final _that = this;
switch (_that) {
case SingleGesture() when single != null:
return single(_that);case GestureGroup() when group != null:
return group(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( Gesture gesture)?  single,TResult Function( String name,  bool enabled,  Condition? conditions,  String? id,  String? threshold,  int? resumeTimeout,  bool? accelerated,  bool? blockEvents,  bool? clearModifiers,  bool? setLastTrigger,  Condition? endConditions,  List<MouseButtonValue>? mouseButtons,  bool? mouseButtonsExactOrder,  FingerRange? fingers,  TriggerSpeed? speed,  bool? instant,  bool? lockPointer,  Map<String, dynamic> extra,  List<GestureEntry> children,  int? editId)?  group,required TResult orElse(),}) {final _that = this;
switch (_that) {
case SingleGesture() when single != null:
return single(_that.gesture);case GestureGroup() when group != null:
return group(_that.name,_that.enabled,_that.conditions,_that.id,_that.threshold,_that.resumeTimeout,_that.accelerated,_that.blockEvents,_that.clearModifiers,_that.setLastTrigger,_that.endConditions,_that.mouseButtons,_that.mouseButtonsExactOrder,_that.fingers,_that.speed,_that.instant,_that.lockPointer,_that.extra,_that.children,_that.editId);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( Gesture gesture)  single,required TResult Function( String name,  bool enabled,  Condition? conditions,  String? id,  String? threshold,  int? resumeTimeout,  bool? accelerated,  bool? blockEvents,  bool? clearModifiers,  bool? setLastTrigger,  Condition? endConditions,  List<MouseButtonValue>? mouseButtons,  bool? mouseButtonsExactOrder,  FingerRange? fingers,  TriggerSpeed? speed,  bool? instant,  bool? lockPointer,  Map<String, dynamic> extra,  List<GestureEntry> children,  int? editId)  group,}) {final _that = this;
switch (_that) {
case SingleGesture():
return single(_that.gesture);case GestureGroup():
return group(_that.name,_that.enabled,_that.conditions,_that.id,_that.threshold,_that.resumeTimeout,_that.accelerated,_that.blockEvents,_that.clearModifiers,_that.setLastTrigger,_that.endConditions,_that.mouseButtons,_that.mouseButtonsExactOrder,_that.fingers,_that.speed,_that.instant,_that.lockPointer,_that.extra,_that.children,_that.editId);}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( Gesture gesture)?  single,TResult? Function( String name,  bool enabled,  Condition? conditions,  String? id,  String? threshold,  int? resumeTimeout,  bool? accelerated,  bool? blockEvents,  bool? clearModifiers,  bool? setLastTrigger,  Condition? endConditions,  List<MouseButtonValue>? mouseButtons,  bool? mouseButtonsExactOrder,  FingerRange? fingers,  TriggerSpeed? speed,  bool? instant,  bool? lockPointer,  Map<String, dynamic> extra,  List<GestureEntry> children,  int? editId)?  group,}) {final _that = this;
switch (_that) {
case SingleGesture() when single != null:
return single(_that.gesture);case GestureGroup() when group != null:
return group(_that.name,_that.enabled,_that.conditions,_that.id,_that.threshold,_that.resumeTimeout,_that.accelerated,_that.blockEvents,_that.clearModifiers,_that.setLastTrigger,_that.endConditions,_that.mouseButtons,_that.mouseButtonsExactOrder,_that.fingers,_that.speed,_that.instant,_that.lockPointer,_that.extra,_that.children,_that.editId);case _:
  return null;

}
}

}

/// @nodoc


class SingleGesture extends GestureEntry {
  const SingleGesture(this.gesture): super._();
  

 final  Gesture gesture;

/// Create a copy of GestureEntry
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SingleGestureCopyWith<SingleGesture> get copyWith => _$SingleGestureCopyWithImpl<SingleGesture>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SingleGesture&&(identical(other.gesture, gesture) || other.gesture == gesture));
}


@override
int get hashCode => Object.hash(runtimeType,gesture);

@override
String toString() {
  return 'GestureEntry.single(gesture: $gesture)';
}


}

/// @nodoc
abstract mixin class $SingleGestureCopyWith<$Res> implements $GestureEntryCopyWith<$Res> {
  factory $SingleGestureCopyWith(SingleGesture value, $Res Function(SingleGesture) _then) = _$SingleGestureCopyWithImpl;
@useResult
$Res call({
 Gesture gesture
});




}
/// @nodoc
class _$SingleGestureCopyWithImpl<$Res>
    implements $SingleGestureCopyWith<$Res> {
  _$SingleGestureCopyWithImpl(this._self, this._then);

  final SingleGesture _self;
  final $Res Function(SingleGesture) _then;

/// Create a copy of GestureEntry
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? gesture = null,}) {
  return _then(SingleGesture(
null == gesture ? _self.gesture : gesture // ignore: cast_nullable_to_non_nullable
as Gesture,
  ));
}


}

/// @nodoc


class GestureGroup extends GestureEntry {
  const GestureGroup({this.name = '', this.enabled = true, this.conditions, this.id, this.threshold, this.resumeTimeout, this.accelerated, this.blockEvents, this.clearModifiers, this.setLastTrigger, this.endConditions, final  List<MouseButtonValue>? mouseButtons, this.mouseButtonsExactOrder, this.fingers, this.speed, this.instant, this.lockPointer, final  Map<String, dynamic> extra = const <String, dynamic>{}, final  List<GestureEntry> children = const <GestureEntry>[], this.editId}): _mouseButtons = mouseButtons,_extra = extra,_children = children,super._();
  

@JsonKey() final  String name;
@JsonKey() final  bool enabled;
/// Conditions the daemon applies to every gesture in this group. Unlike
/// the shared properties below, conditions genuinely compose: the daemon
/// AND-merges a group's conditions into each descendant's own.
 final  Condition? conditions;
/// Shared trigger properties. The daemon copies each of these onto every
/// gesture in the subtree that does not set the key itself, see
/// [GestureGroup] docs on why a descendant setting the same key is an
/// unresolvable conflict rather than an override.
 final  String? id;
 final  String? threshold;
 final  int? resumeTimeout;
 final  bool? accelerated;
 final  bool? blockEvents;
 final  bool? clearModifiers;
 final  bool? setLastTrigger;
 final  Condition? endConditions;
 final  List<MouseButtonValue>? _mouseButtons;
 List<MouseButtonValue>? get mouseButtons {
  final value = _mouseButtons;
  if (value == null) return null;
  if (_mouseButtons is EqualUnmodifiableListView) return _mouseButtons;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(value);
}

 final  bool? mouseButtonsExactOrder;
 final  FingerRange? fingers;
 final  TriggerSpeed? speed;
 final  bool? instant;
 final  bool? lockPointer;
/// Unmodelled properties of the group node, preserved for round-trip.
 final  Map<String, dynamic> _extra;
/// Unmodelled properties of the group node, preserved for round-trip.
@JsonKey() Map<String, dynamic> get extra {
  if (_extra is EqualUnmodifiableMapView) return _extra;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_extra);
}

 final  List<GestureEntry> _children;
@JsonKey() List<GestureEntry> get children {
  if (_children is EqualUnmodifiableListView) return _children;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_children);
}

/// The editing entity's id, in memory only; never serialized.
 final  int? editId;

/// Create a copy of GestureEntry
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GestureGroupCopyWith<GestureGroup> get copyWith => _$GestureGroupCopyWithImpl<GestureGroup>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GestureGroup&&(identical(other.name, name) || other.name == name)&&(identical(other.enabled, enabled) || other.enabled == enabled)&&(identical(other.conditions, conditions) || other.conditions == conditions)&&(identical(other.id, id) || other.id == id)&&(identical(other.threshold, threshold) || other.threshold == threshold)&&(identical(other.resumeTimeout, resumeTimeout) || other.resumeTimeout == resumeTimeout)&&(identical(other.accelerated, accelerated) || other.accelerated == accelerated)&&(identical(other.blockEvents, blockEvents) || other.blockEvents == blockEvents)&&(identical(other.clearModifiers, clearModifiers) || other.clearModifiers == clearModifiers)&&(identical(other.setLastTrigger, setLastTrigger) || other.setLastTrigger == setLastTrigger)&&(identical(other.endConditions, endConditions) || other.endConditions == endConditions)&&const DeepCollectionEquality().equals(other._mouseButtons, _mouseButtons)&&(identical(other.mouseButtonsExactOrder, mouseButtonsExactOrder) || other.mouseButtonsExactOrder == mouseButtonsExactOrder)&&(identical(other.fingers, fingers) || other.fingers == fingers)&&(identical(other.speed, speed) || other.speed == speed)&&(identical(other.instant, instant) || other.instant == instant)&&(identical(other.lockPointer, lockPointer) || other.lockPointer == lockPointer)&&const DeepCollectionEquality().equals(other._extra, _extra)&&const DeepCollectionEquality().equals(other._children, _children)&&(identical(other.editId, editId) || other.editId == editId));
}


@override
int get hashCode => Object.hashAll([runtimeType,name,enabled,conditions,id,threshold,resumeTimeout,accelerated,blockEvents,clearModifiers,setLastTrigger,endConditions,const DeepCollectionEquality().hash(_mouseButtons),mouseButtonsExactOrder,fingers,speed,instant,lockPointer,const DeepCollectionEquality().hash(_extra),const DeepCollectionEquality().hash(_children),editId]);

@override
String toString() {
  return 'GestureEntry.group(name: $name, enabled: $enabled, conditions: $conditions, id: $id, threshold: $threshold, resumeTimeout: $resumeTimeout, accelerated: $accelerated, blockEvents: $blockEvents, clearModifiers: $clearModifiers, setLastTrigger: $setLastTrigger, endConditions: $endConditions, mouseButtons: $mouseButtons, mouseButtonsExactOrder: $mouseButtonsExactOrder, fingers: $fingers, speed: $speed, instant: $instant, lockPointer: $lockPointer, extra: $extra, children: $children, editId: $editId)';
}


}

/// @nodoc
abstract mixin class $GestureGroupCopyWith<$Res> implements $GestureEntryCopyWith<$Res> {
  factory $GestureGroupCopyWith(GestureGroup value, $Res Function(GestureGroup) _then) = _$GestureGroupCopyWithImpl;
@useResult
$Res call({
 String name, bool enabled, Condition? conditions, String? id, String? threshold, int? resumeTimeout, bool? accelerated, bool? blockEvents, bool? clearModifiers, bool? setLastTrigger, Condition? endConditions, List<MouseButtonValue>? mouseButtons, bool? mouseButtonsExactOrder, FingerRange? fingers, TriggerSpeed? speed, bool? instant, bool? lockPointer, Map<String, dynamic> extra, List<GestureEntry> children, int? editId
});


$ConditionCopyWith<$Res>? get conditions;$ConditionCopyWith<$Res>? get endConditions;$FingerRangeCopyWith<$Res>? get fingers;

}
/// @nodoc
class _$GestureGroupCopyWithImpl<$Res>
    implements $GestureGroupCopyWith<$Res> {
  _$GestureGroupCopyWithImpl(this._self, this._then);

  final GestureGroup _self;
  final $Res Function(GestureGroup) _then;

/// Create a copy of GestureEntry
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? name = null,Object? enabled = null,Object? conditions = freezed,Object? id = freezed,Object? threshold = freezed,Object? resumeTimeout = freezed,Object? accelerated = freezed,Object? blockEvents = freezed,Object? clearModifiers = freezed,Object? setLastTrigger = freezed,Object? endConditions = freezed,Object? mouseButtons = freezed,Object? mouseButtonsExactOrder = freezed,Object? fingers = freezed,Object? speed = freezed,Object? instant = freezed,Object? lockPointer = freezed,Object? extra = null,Object? children = null,Object? editId = freezed,}) {
  return _then(GestureGroup(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,enabled: null == enabled ? _self.enabled : enabled // ignore: cast_nullable_to_non_nullable
as bool,conditions: freezed == conditions ? _self.conditions : conditions // ignore: cast_nullable_to_non_nullable
as Condition?,id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,threshold: freezed == threshold ? _self.threshold : threshold // ignore: cast_nullable_to_non_nullable
as String?,resumeTimeout: freezed == resumeTimeout ? _self.resumeTimeout : resumeTimeout // ignore: cast_nullable_to_non_nullable
as int?,accelerated: freezed == accelerated ? _self.accelerated : accelerated // ignore: cast_nullable_to_non_nullable
as bool?,blockEvents: freezed == blockEvents ? _self.blockEvents : blockEvents // ignore: cast_nullable_to_non_nullable
as bool?,clearModifiers: freezed == clearModifiers ? _self.clearModifiers : clearModifiers // ignore: cast_nullable_to_non_nullable
as bool?,setLastTrigger: freezed == setLastTrigger ? _self.setLastTrigger : setLastTrigger // ignore: cast_nullable_to_non_nullable
as bool?,endConditions: freezed == endConditions ? _self.endConditions : endConditions // ignore: cast_nullable_to_non_nullable
as Condition?,mouseButtons: freezed == mouseButtons ? _self._mouseButtons : mouseButtons // ignore: cast_nullable_to_non_nullable
as List<MouseButtonValue>?,mouseButtonsExactOrder: freezed == mouseButtonsExactOrder ? _self.mouseButtonsExactOrder : mouseButtonsExactOrder // ignore: cast_nullable_to_non_nullable
as bool?,fingers: freezed == fingers ? _self.fingers : fingers // ignore: cast_nullable_to_non_nullable
as FingerRange?,speed: freezed == speed ? _self.speed : speed // ignore: cast_nullable_to_non_nullable
as TriggerSpeed?,instant: freezed == instant ? _self.instant : instant // ignore: cast_nullable_to_non_nullable
as bool?,lockPointer: freezed == lockPointer ? _self.lockPointer : lockPointer // ignore: cast_nullable_to_non_nullable
as bool?,extra: null == extra ? _self._extra : extra // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,children: null == children ? _self._children : children // ignore: cast_nullable_to_non_nullable
as List<GestureEntry>,editId: freezed == editId ? _self.editId : editId // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}

/// Create a copy of GestureEntry
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ConditionCopyWith<$Res>? get conditions {
    if (_self.conditions == null) {
    return null;
  }

  return $ConditionCopyWith<$Res>(_self.conditions!, (value) {
    return _then(_self.copyWith(conditions: value));
  });
}/// Create a copy of GestureEntry
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$ConditionCopyWith<$Res>? get endConditions {
    if (_self.endConditions == null) {
    return null;
  }

  return $ConditionCopyWith<$Res>(_self.endConditions!, (value) {
    return _then(_self.copyWith(endConditions: value));
  });
}/// Create a copy of GestureEntry
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FingerRangeCopyWith<$Res>? get fingers {
    if (_self.fingers == null) {
    return null;
  }

  return $FingerRangeCopyWith<$Res>(_self.fingers!, (value) {
    return _then(_self.copyWith(fingers: value));
  });
}
}

// dart format on
