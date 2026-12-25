package diff_test

import clay ".."
import "core:c"

foreign import ClayC "../build/clay_c.a"

@(link_prefix = "Clay_", default_calling_convention = "c")
foreign ClayC {
	_OpenElement :: proc() ---
	_OpenElementWithId :: proc(id: clay.ElementId) ---
	_CloseElement :: proc() ---
	_ConfigureOpenElement :: proc(config: clay.ElementDeclaration) ---
	_HashString :: proc(key: clay.String, seed: u32) -> clay.ElementId ---
	_HashStringWithOffset :: proc(key: clay.String, index: u32, seed: u32) -> clay.ElementId ---
	_OpenTextElement :: proc(text: clay.String, textConfig: clay.TextElementConfig) ---

	MinMemorySize :: proc() -> u32 ---
	CreateArenaWithCapacityAndMemory :: proc(capacity: c.size_t, offset: [^]u8) -> clay.Arena ---
	SetPointerState :: proc(position: clay.Vector2, pointerDown: bool) ---
	GetPointerState :: proc() -> clay.PointerData ---
	Initialize :: proc(arena: clay.Arena, layoutDimensions: clay.Dimensions, errorHandler: clay.ErrorHandler) -> ^clay.Context ---
	GetCurrentContext :: proc() -> ^clay.Context ---
	SetCurrentContext :: proc(ctx: ^clay.Context) ---
	UpdateScrollContainers :: proc(enableDragScrolling: bool, scrollDelta: clay.Vector2, deltaTime: c.float) ---
	SetLayoutDimensions :: proc(dimensions: clay.Dimensions) ---
	BeginLayout :: proc() ---
	EndLayout :: proc(deltaTime: c.float) -> clay.ClayArray(clay.RenderCommand) ---
	GetOpenElementId :: proc() -> u32 ---
	GetElementId :: proc(id: clay.String) -> clay.ElementId ---
	GetElementIdWithIndex :: proc(id: clay.String, index: u32) -> clay.ElementId ---
	GetElementData :: proc(id: clay.ElementId) -> clay.ElementData ---
	Hovered :: proc() -> bool ---
	OnHover :: proc(onHoverFunction: proc "c" (id: clay.ElementId, pointerData: clay.PointerData, userData: rawptr), userData: rawptr) ---
	PointerOver :: proc(id: clay.ElementId) -> bool ---
	GetPointerOverIds :: proc() -> clay.ElementIdArray ---
	GetScrollOffset :: proc() -> clay.Vector2 ---
	GetScrollContainerData :: proc(id: clay.ElementId) -> clay.ScrollContainerData ---
	SetMeasureTextFunction :: proc(measureTextFunction: proc "c" (text: clay.StringSlice, config: ^clay.TextElementConfig, userData: rawptr) -> clay.Dimensions, userData: rawptr) ---
	RenderCommandArray_Get :: proc(array: ^clay.ClayArray(clay.RenderCommand), index: i32) -> ^clay.RenderCommand ---
	SetDebugModeEnabled :: proc(enabled: bool) ---
	IsDebugModeEnabled :: proc() -> bool ---
	SetCullingEnabled :: proc(enabled: bool) ---
	EaseOut :: proc(arguments: clay.TransitionCallbackArguments) -> bool ---
}

c_configure :: proc(config: clay.ElementDeclaration) -> bool {
	_ConfigureOpenElement(config)
	return true
}

@(deferred_none = _CloseElement)
c_ui_id :: proc(id: clay.ElementId) -> proc(config: clay.ElementDeclaration) -> bool {
	_OpenElementWithId(id)
	return c_configure
}

@(deferred_none = _CloseElement)
c_ui_auto :: proc() -> proc(config: clay.ElementDeclaration) -> bool {
	_OpenElement()
	return c_configure
}

c_ui :: proc {
	c_ui_id,
	c_ui_auto,
}

c_id :: proc(label: string, index: u32 = 0) -> clay.ElementId {
	return(
		_HashStringWithOffset(clay.MakeString(label), index, 0) if index != 0 else _HashString(clay.MakeString(label), 0) \
	)
}

c_text :: proc(text: string, config: clay.TextElementConfig) {
	_OpenTextElement(clay.MakeString(text), config)
}
