import 'package:flutter/foundation.dart';

/// The desired enabled state for a protected Android component.
enum ComponentState {
  /// The component should be explicitly enabled.
  enabled,

  /// The component should be explicitly disabled.
  disabled,

  /// The component should respect its manifest default value.
  defaultState,
}

/// Describes an Android component (activity, service, receiver) that should
/// be protected during icon switches.
///
/// When the plugin toggles activity-alias states to change the launcher icon,
/// it can inadvertently affect the enabled state of other components declared
/// in the manifest. Registering a component as "protected" tells the plugin
/// to restore it to [desiredState] after every icon change and during
/// boot/update recovery.
@immutable
class ProtectedComponent {
  const ProtectedComponent({
    required this.className,
    required this.desiredState,
  });

  /// The fully-qualified class name of the component.
  ///
  /// Example: `'com.moengage.pushbase.activities.PushTracker'`
  final String className;

  /// The state the component should be restored to after icon changes.
  final ComponentState desiredState;

  /// Serialises this component to a map for platform channel transport.
  Map<String, Object?> toMap() => {
        'className': className,
        'desiredState': desiredState.name,
      };

  @override
  bool operator ==(Object other) =>
      other is ProtectedComponent &&
      other.className == className &&
      other.desiredState == desiredState;

  @override
  int get hashCode => Object.hash(className, desiredState);

  @override
  String toString() =>
      'ProtectedComponent(className=$className, state=${desiredState.name})';
}
