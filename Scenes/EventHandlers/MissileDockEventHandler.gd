extends Resource

class_name MissileDockEventHandler

signal OnMissileArmed(Mis : MissileItem, Owner : Captain)
signal OnMissileDissarmed(Owner : Captain)
signal OnMissileDirectionChanged(NewDir : float, Owner : Captain)
signal OnMissileDirectionCustom()
signal OnMissileDirectionCustomOffset(offset : float)
signal MissileLaunched(Mis : Array[MissileItem], Owner : Captain, User : Captain)
signal MissileCustomLaunch()
signal MissileAdded(Mis : MissileItem, Owner : Captain)
signal MissileRemoved(Mis : MissileItem, Owner : Captain)

func MissileDirectionChanged(Dir : float, Owner : Captain) -> void:
	OnMissileDirectionChanged.emit(Dir, Owner)

func MissileDirectionCustom() -> void:
	OnMissileDirectionCustom.emit()

func MissileDirectionCustomOffset(offset : float) -> void:
	OnMissileDirectionCustomOffset.emit(offset)

func OnMissileCustomLaunch() -> void:
	MissileCustomLaunch.emit()

func MissileArmed(Mis : MissileItem, Owner : Captain) -> void:
	OnMissileArmed.emit(Mis, Owner)
func MissileDissarmed(Owner : Captain) -> void:
	OnMissileDissarmed.emit(Owner)
func OnMissileLaunched(Mis : Array[MissileItem], Owner : MapShip, User : MapShip) -> void:
	MissileLaunched.emit(Mis, Owner, User)
func OnMissileAdded(Mis : MissileItem, Owner : Captain) -> void:
	MissileAdded.emit(Mis, Owner)
func OnMissileRemoved(Mis : MissileItem, Owner : Captain) -> void:
	MissileRemoved.emit(Mis, Owner)
