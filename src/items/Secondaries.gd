class_name Secondaries
extends RefCounted

# The lasting secondary weapons sold on the merchant's third shop tab (ShopMenu). The bow
# is owned from the start; the other three are bought once for Tuning.secondary_price coins
# and then stay owned in SaveData. Selecting an owned secondary is free, so the shop doubles
# as the secondary menu: it can switch back to the bow or any other purchase. The equipped
# kind is mirrored into Game.secondary while a floor is running, where the player reads it.

enum Kind { BOW, STAFF, CATAPULT, AXE }

const NAMES := {
	Kind.BOW: "Bow",
	Kind.STAFF: "Wizard Staff",
	Kind.CATAPULT: "Catapult",
	Kind.AXE: "Axe Arm",
}

const DESCRIPTIONS := {
	Kind.BOW: "Charged arrows",
	Kind.STAFF: "Three purple blasts",
	Kind.CATAPULT: "Slow arm, wide blast",
	Kind.AXE: "Boomerang, parry for more",
}

# Placeholders, listed in PENDING_ASSETS.md. The bow uses the HUD's arrow icon.
const ICONS := {
	Kind.BOW: preload("res://assets/sprites/hud/arrow_count.png"),
	Kind.STAFF: preload("res://assets/sprites/secondary/wizard_staff.png"),
	Kind.CATAPULT: preload("res://assets/sprites/secondary/rock_catapult.png"),
	Kind.AXE: preload("res://assets/sprites/secondary/axe_arm.png"),
}

static func is_valid(kind: int) -> bool:
	return kind == Kind.BOW or kind == Kind.STAFF or kind == Kind.CATAPULT or kind == Kind.AXE

static func owned(kind: int) -> bool:
	return SaveData.owned_secondaries.has(kind)

# An old or edited save can name a kind that no longer exists; treat it as the bow.
static func equipped() -> int:
	var kind := SaveData.equipped_secondary
	return kind if is_valid(kind) && owned(kind) else Kind.BOW

static func price(kind: int) -> int:
	return 0 if owned(kind) else roundi(Tuning.secondary_price)

static func description(kind: int) -> String:
	return String(DESCRIPTIONS.get(kind, ""))

# Buying an unowned secondary deducts both the purse and banked coins, like an upgrade.
# Buying an owned one just switches to it, so the shop can be used as the secondary menu.
static func buy(kind: int) -> Game.Purchase:
	if !is_valid(kind):
		return Game.Purchase.TOO_POOR
	if owned(kind):
		return select(kind)
	var cost := price(kind)
	if Game.coins < cost:
		return Game.Purchase.TOO_POOR
	Game.add_coins(-cost)
	SaveData.coins = maxi(SaveData.coins - cost, 0)
	var now_owned: Array[int] = SaveData.owned_secondaries.duplicate()
	now_owned.append(kind)
	SaveData.owned_secondaries = now_owned
	select(kind) # Also banks the purchase through SaveData.save()
	return Game.Purchase.BOUGHT

static func select(kind: int) -> Game.Purchase:
	if !is_valid(kind) || !owned(kind):
		return Game.Purchase.TOO_POOR
	SaveData.equipped_secondary = kind
	Game.secondary = kind # So a switch made in the shop takes effect without a new floor
	SaveData.save()
	Game.secondary_equipped.emit(kind)
	return Game.Purchase.BOUGHT
