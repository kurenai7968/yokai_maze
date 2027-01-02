class_name UiConfig
extends RefCounted

# Presentation / HUD / Board camera / VFX / Modal layout constants.

# Board camera & gesture thresholds
const MIN_ZOOM: float = 1.0
const MAX_ZOOM: float = 2.0
const DRAG_THRESHOLD_PX: float = 10.0

# Board VFX caps
const MAX_DAMAGE_POPUPS: int = 36
const MAX_VFX_EFFECTS: int = 80

# Battle HUD layout dimensions
const RECIPE_PANEL_WIDTH: float = 224.0
const BOARD_MARGIN_LEFT: float = 16.0
const BOARD_MARGIN_TOP: float = 64.0
const BOARD_MARGIN_RIGHT_EXTRA: float = 22.0
const BOARD_MARGIN_BOTTOM: float = 92.0

# Shared Modal defaults (used by ModalBase)
const MODAL_POP_DURATION: float = 0.16
const MODAL_DIM_COLOR: Color = Color(0.08, 0.06, 0.05, 0.56)
const MODAL_DEFAULT_WIDTH_RATIO: float = 0.86
const MODAL_DEFAULT_HEIGHT_RATIO: float = 0.84
const MODAL_DEFAULT_MAX_WIDTH: float = 920.0
const MODAL_DEFAULT_MAX_HEIGHT: float = 580.0
const MODAL_DEFAULT_MIN_WIDTH: float = 280.0
const MODAL_DEFAULT_MIN_HEIGHT: float = 240.0
