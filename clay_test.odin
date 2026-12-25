#+test
package clay

import "core:testing"

@(private = "file")
_test_measure_text :: proc "c" (
	text: StringSlice,
	config: ^TextElementConfig,
	_: rawptr,
) -> Dimensions {
	return {width = f32(text.length) * f32(config.fontSize) * 0.5, height = f32(config.fontSize)}
}

@(private = "file")
_test_init :: proc(t: ^testing.T, dims: Dimensions) -> []u8 {
	mem := make([]u8, MinMemorySize())
	arena := CreateArenaWithCapacityAndMemory(uint(len(mem)), raw_data(mem))
	ctx := Initialize(arena, dims, {})
	testing.expect(t, ctx != nil, "Initialize returned nil")
	SetMeasureTextFunction(_test_measure_text, nil)
	return mem
}

@(test)
test_pointer_hover_and_floating_capture :: proc(t: ^testing.T) {
	mem := _test_init(t, {400, 300})
	defer delete(mem)
	defer SetCurrentContext(nil)

	BeginLayout()
	if UI(ID("Back"))(
	{layout = {sizing = {SizingGrow({}), SizingGrow({})}}, backgroundColor = {10, 10, 10, 255}},
	) {
		if UI(ID("Modal"))(
		{
			layout = {sizing = {SizingFixed(100), SizingFixed(100)}},
			backgroundColor = {200, 50, 50, 255},
			floating = {
				attachTo = .Root,
				attachment = {element = .CenterCenter, parent = .CenterCenter},
				zIndex = 10,
				pointerCaptureMode = .Capture,
			},
		},
		) {}
	}
	_ = EndLayout(0)

	SetPointerState({200, 150}, true)
	testing.expect(t, PointerOver(ID("Modal")))
	testing.expect(t, !PointerOver(ID("Back")), "captured modal should block pointer from Back")

	SetPointerState({10, 10}, false)
	testing.expect(t, !PointerOver(ID("Modal")))
	testing.expect(t, PointerOver(ID("Back")))
}

@(test)
test_debug_mode_smoke :: proc(t: ^testing.T) {
	mem := _test_init(t, {1200, 800})
	defer delete(mem)
	defer SetCurrentContext(nil)

	SetDebugModeEnabled(true)
	testing.expect(t, IsDebugModeEnabled())

	BeginLayout()
	if UI(ID("App"))(
	{
		layout = {sizing = {SizingGrow({}), SizingGrow({})}, padding = PaddingAll(12)},
		backgroundColor = {30, 30, 30, 255},
		cornerRadius = CornerRadiusAll(6),
		border = {color = {255, 255, 255, 255}, width = BorderOutside(1)},
	},
	) {
		Text("Hello Debug", {fontSize = 16, textColor = {255, 255, 255, 255}})
	}
	cmds := EndLayout(0)
	testing.expect(t, cmds.length > 5, "debug mode should emit debug inspector render commands")
}

@(test)
test_reset_measure_text_cache :: proc(t: ^testing.T) {
	mem := _test_init(t, {400, 200})
	defer delete(mem)
	defer SetCurrentContext(nil)

	BeginLayout()
	Text("cached text", {fontSize = 16, textColor = {255, 255, 255, 255}})
	_ = EndLayout(0)

	ResetMeasureTextCache()

	BeginLayout()
	Text("cached text", {fontSize = 16, textColor = {255, 255, 255, 255}})
	cmds := EndLayout(0)
	testing.expect_value(t, cmds.length, i32(1))
}
