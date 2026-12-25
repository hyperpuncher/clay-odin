package bench

import clay ".."
import "core:c"
import "core:fmt"
import "core:os"
import "core:strconv"
import "core:time"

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
	Initialize :: proc(arena: clay.Arena, layoutDimensions: clay.Dimensions, errorHandler: clay.ErrorHandler) -> ^clay.Context ---
	SetCurrentContext :: proc(ctx: ^clay.Context) ---
	SetLayoutDimensions :: proc(dimensions: clay.Dimensions) ---
	BeginLayout :: proc() ---
	EndLayout :: proc(deltaTime: c.float) -> clay.ClayArray(clay.RenderCommand) ---
	GetScrollOffset :: proc() -> clay.Vector2 ---
	SetMeasureTextFunction :: proc(measureTextFunction: proc "c" (text: clay.StringSlice, config: ^clay.TextElementConfig, userData: rawptr) -> clay.Dimensions, userData: rawptr) ---
}

@(private = "file")
_c_configure :: proc(config: clay.ElementDeclaration) -> bool {
	_ConfigureOpenElement(config)
	return true
}

@(deferred_none = _CloseElement)
@(private = "file")
_c_ui_id :: proc(id: clay.ElementId) -> proc(config: clay.ElementDeclaration) -> bool {
	_OpenElementWithId(id)
	return _c_configure
}

@(deferred_none = _CloseElement)
@(private = "file")
_c_ui_auto :: proc() -> proc(config: clay.ElementDeclaration) -> bool {
	_OpenElement()
	return _c_configure
}

@(private = "file")
_c_ui :: proc {
	_c_ui_id,
	_c_ui_auto,
}

@(private = "file")
_c_id :: proc(label: string, index: u32 = 0) -> clay.ElementId {
	return(
		_HashStringWithOffset(clay.MakeString(label), index, 0) if index != 0 else _HashString(clay.MakeString(label), 0) \
	)
}

@(private = "file")
_c_text :: proc(text: string, config: clay.TextElementConfig) {
	s := clay.MakeString(text)
	s.isStaticallyAllocated = true
	_OpenTextElement(s, config)
}

@(private = "file")
_measure_text :: proc "c" (
	text: clay.StringSlice,
	config: ^clay.TextElementConfig,
	_: rawptr,
) -> clay.Dimensions {
	return {width = f32(text.length) * f32(config.fontSize) * 0.5, height = f32(config.fontSize)}
}

@(private = "file")
_run_odin_layout :: proc(rows: u32) -> i32 {
	clay.BeginLayout()
	if clay.UI(clay.ID("App"))(
	{
		layout = {
			sizing = {clay.SizingGrow({}), clay.SizingGrow({})},
			padding = clay.PaddingAll(12),
			childGap = 12,
		},
		backgroundColor = {18, 18, 22, 255},
	},
	) {
		if clay.UI(clay.ID("Sidebar"))(
		{
			layout = {
				sizing = {clay.SizingFixed(220), clay.SizingGrow({})},
				padding = clay.PaddingAll(8),
				childGap = 6,
				layoutDirection = .TopToBottom,
			},
			backgroundColor = {28, 28, 34, 255},
			cornerRadius = clay.CornerRadiusAll(8),
		},
		) {
			for i in u32(0) ..< 12 {
				if clay.UI(clay.ID("Nav", i))(
				{
					layout = {
						sizing = {clay.SizingGrow({}), clay.SizingFixed(32)},
						padding = {8, 8, 0, 0},
						childAlignment = {y = .Center},
					},
					backgroundColor = {44, 44, 52, 255},
					cornerRadius = clay.CornerRadiusAll(4),
				},
				) {
					clay.Text(
						"Navigation Entry",
						{fontSize = 14, textColor = {235, 235, 240, 255}},
					)
				}
			}
		}
		if clay.UI(clay.ID("Feed"))(
		{
			layout = {
				sizing = {clay.SizingGrow({}), clay.SizingGrow({})},
				layoutDirection = .TopToBottom,
				childGap = 8,
			},
			clip = {vertical = true, childOffset = clay.GetScrollOffset()},
		},
		) {
			for i in u32(0) ..< rows {
				if clay.UI(clay.ID("Row", i))(
				{
					layout = {
						sizing = {clay.SizingGrow({}), clay.SizingFit({})},
						padding = clay.PaddingAll(10),
						childGap = 10,
						childAlignment = {y = .Center},
					},
					backgroundColor = {32, 32, 40, 255},
					cornerRadius = clay.CornerRadiusAll(6),
					border = {color = {60, 60, 72, 255}, width = clay.BorderOutside(1)},
				},
				) {
					if clay.UI()(
					{
						layout = {sizing = {clay.SizingFixed(48), clay.SizingFixed(48)}},
						backgroundColor = {90, 120, 200, 255},
						cornerRadius = clay.CornerRadiusAll(4),
					},
					) {}
					if clay.UI()(
					{
						layout = {
							sizing = {clay.SizingGrow({}), clay.SizingFit({})},
							layoutDirection = .TopToBottom,
							childGap = 4,
						},
					},
					) {
						clay.Text(
							"Track Title Goes Here",
							{fontSize = 16, textColor = {250, 250, 255, 255}},
						)
						clay.Text(
							"Artist Name and Album Description That May Wrap Across Multiple Lines",
							{fontSize = 13, textColor = {160, 160, 175, 255}, wrapMode = .Words},
						)
					}
					if clay.UI()(
					{
						layout = {
							sizing = {clay.SizingFixed(60), clay.SizingFixed(24)},
							childAlignment = {.Center, .Center},
						},
					},
					) {
						clay.Text("03:45", {fontSize = 13, textColor = {180, 180, 190, 255}})
					}
				}
			}
		}
	}
	cmds := clay.EndLayout(0)
	return cmds.length
}

@(private = "file")
_run_c_layout :: proc(rows: u32) -> i32 {
	BeginLayout()
	if _c_ui(_c_id("App"))(
	{
		layout = {
			sizing = {clay.SizingGrow({}), clay.SizingGrow({})},
			padding = clay.PaddingAll(12),
			childGap = 12,
		},
		backgroundColor = {18, 18, 22, 255},
	},
	) {
		if _c_ui(_c_id("Sidebar"))(
		{
			layout = {
				sizing = {clay.SizingFixed(220), clay.SizingGrow({})},
				padding = clay.PaddingAll(8),
				childGap = 6,
				layoutDirection = .TopToBottom,
			},
			backgroundColor = {28, 28, 34, 255},
			cornerRadius = clay.CornerRadiusAll(8),
		},
		) {
			for i in u32(0) ..< 12 {
				if _c_ui(_c_id("Nav", i))(
				{
					layout = {
						sizing = {clay.SizingGrow({}), clay.SizingFixed(32)},
						padding = {8, 8, 0, 0},
						childAlignment = {y = .Center},
					},
					backgroundColor = {44, 44, 52, 255},
					cornerRadius = clay.CornerRadiusAll(4),
				},
				) {
					_c_text("Navigation Entry", {fontSize = 14, textColor = {235, 235, 240, 255}})
				}
			}
		}
		if _c_ui(_c_id("Feed"))(
		{
			layout = {
				sizing = {clay.SizingGrow({}), clay.SizingGrow({})},
				layoutDirection = .TopToBottom,
				childGap = 8,
			},
			clip = {vertical = true, childOffset = GetScrollOffset()},
		},
		) {
			for i in u32(0) ..< rows {
				if _c_ui(_c_id("Row", i))(
				{
					layout = {
						sizing = {clay.SizingGrow({}), clay.SizingFit({})},
						padding = clay.PaddingAll(10),
						childGap = 10,
						childAlignment = {y = .Center},
					},
					backgroundColor = {32, 32, 40, 255},
					cornerRadius = clay.CornerRadiusAll(6),
					border = {color = {60, 60, 72, 255}, width = clay.BorderOutside(1)},
				},
				) {
					if _c_ui()(
					{
						layout = {sizing = {clay.SizingFixed(48), clay.SizingFixed(48)}},
						backgroundColor = {90, 120, 200, 255},
						cornerRadius = clay.CornerRadiusAll(4),
					},
					) {}
					if _c_ui()(
					{
						layout = {
							sizing = {clay.SizingGrow({}), clay.SizingFit({})},
							layoutDirection = .TopToBottom,
							childGap = 4,
						},
					},
					) {
						_c_text(
							"Track Title Goes Here",
							{fontSize = 16, textColor = {250, 250, 255, 255}},
						)
						_c_text(
							"Artist Name and Album Description That May Wrap Across Multiple Lines",
							{fontSize = 13, textColor = {160, 160, 175, 255}, wrapMode = .Words},
						)
					}
					if _c_ui()(
					{
						layout = {
							sizing = {clay.SizingFixed(60), clay.SizingFixed(24)},
							childAlignment = {.Center, .Center},
						},
					},
					) {
						_c_text("03:45", {fontSize = 13, textColor = {180, 180, 190, 255}})
					}
				}
			}
		}
	}
	cmds := EndLayout(0)
	return cmds.length
}


@(private = "file")
_run_odin_4k_grid :: proc() -> i32 {
	clay.BeginLayout()
	if clay.UI(clay.ID("Grid4K"))(
	{
		layout = {
			sizing = {clay.SizingGrow({}), clay.SizingGrow({})},
			padding = clay.PaddingAll(16),
			childGap = 12,
			layoutDirection = .TopToBottom,
		},
		backgroundColor = {14, 14, 18, 255},
	},
	) {
		for row in u32(0) ..< 18 {
			if clay.UI(clay.ID("GRow", row))(
			{layout = {sizing = {clay.SizingGrow({}), clay.SizingFit({})}, childGap = 12}},
			) {
				for col in u32(0) ..< 8 {
					idx := row * 8 + col
					if clay.UI(clay.ID("Card", idx))(
					{
						layout = {
							sizing = {clay.SizingGrow({}), clay.SizingFixed(104)},
							padding = clay.PaddingAll(10),
							childGap = 8,
						},
						backgroundColor = {28, 28, 36, 255},
						cornerRadius = clay.CornerRadiusAll(6),
						border = {color = {55, 55, 70, 255}, width = clay.BorderOutside(1)},
					},
					) {
						if clay.UI()(
						{
							layout = {sizing = {clay.SizingFixed(80), clay.SizingFixed(80)}},
							backgroundColor = {70, 100, 180, 255},
							cornerRadius = clay.CornerRadiusAll(4),
						},
						) {}
						if clay.UI()(
						{
							layout = {
								sizing = {clay.SizingGrow({}), clay.SizingGrow({})},
								layoutDirection = .TopToBottom,
								childGap = 4,
							},
						},
						) {
							clay.Text(
								"Card Title 4K Dense Grid",
								{fontSize = 16, textColor = {245, 245, 250, 255}},
							)
							clay.Text(
								"Subtitle with wrapping text inside a 4K multi-column card layout",
								{
									fontSize = 13,
									textColor = {165, 165, 180, 255},
									wrapMode = .Words,
								},
							)
						}
					}
				}
			}
		}
	}
	cmds := clay.EndLayout(0)
	return cmds.length
}

@(private = "file")
_run_c_4k_grid :: proc() -> i32 {
	BeginLayout()
	if _c_ui(_c_id("Grid4K"))(
	{
		layout = {
			sizing = {clay.SizingGrow({}), clay.SizingGrow({})},
			padding = clay.PaddingAll(16),
			childGap = 12,
			layoutDirection = .TopToBottom,
		},
		backgroundColor = {14, 14, 18, 255},
	},
	) {
		for row in u32(0) ..< 18 {
			if _c_ui(_c_id("GRow", row))(
			{layout = {sizing = {clay.SizingGrow({}), clay.SizingFit({})}, childGap = 12}},
			) {
				for col in u32(0) ..< 8 {
					idx := row * 8 + col
					if _c_ui(_c_id("Card", idx))(
					{
						layout = {
							sizing = {clay.SizingGrow({}), clay.SizingFixed(104)},
							padding = clay.PaddingAll(10),
							childGap = 8,
						},
						backgroundColor = {28, 28, 36, 255},
						cornerRadius = clay.CornerRadiusAll(6),
						border = {color = {55, 55, 70, 255}, width = clay.BorderOutside(1)},
					},
					) {
						if _c_ui()(
						{
							layout = {sizing = {clay.SizingFixed(80), clay.SizingFixed(80)}},
							backgroundColor = {70, 100, 180, 255},
							cornerRadius = clay.CornerRadiusAll(4),
						},
						) {}
						if _c_ui()(
						{
							layout = {
								sizing = {clay.SizingGrow({}), clay.SizingGrow({})},
								layoutDirection = .TopToBottom,
								childGap = 4,
							},
						},
						) {
							_c_text(
								"Card Title 4K Dense Grid",
								{fontSize = 16, textColor = {245, 245, 250, 255}},
							)
							_c_text(
								"Subtitle with wrapping text inside a 4K multi-column card layout",
								{
									fontSize = 13,
									textColor = {165, 165, 180, 255},
									wrapMode = .Words,
								},
							)
						}
					}
				}
			}
		}
	}
	cmds := EndLayout(0)
	return cmds.length
}

main :: proc() {
	iters := 2000
	if len(os.args) > 1 {
		if n, ok := strconv.parse_int(os.args[1]); ok && n > 0 {
			iters = n
		}
	}

	odin_mem := make([]u8, clay.MinMemorySize())
	defer delete(odin_mem)
	c_mem := make([]u8, MinMemorySize())
	defer delete(c_mem)

	clay.Initialize(
		clay.CreateArenaWithCapacityAndMemory(uint(len(odin_mem)), raw_data(odin_mem)),
		{1280, 720},
		{},
	)
	clay.SetMeasureTextFunction(_measure_text, nil)

	Initialize(
		CreateArenaWithCapacityAndMemory(uint(len(c_mem)), raw_data(c_mem)),
		{1280, 720},
		{},
	)
	SetMeasureTextFunction(_measure_text, nil)

	row_counts := [?]u32{20, 100, 300}
	for rows in row_counts {
		// Warmup
		for _ in 0 ..< 20 {
			_ = _run_odin_layout(rows)
			_ = _run_c_layout(rows)
		}

		t0 := time.now()
		o_sink: i64 = 0
		for _ in 0 ..< iters {
			o_sink += i64(_run_odin_layout(rows))
		}
		o_dur := time.since(t0)

		t1 := time.now()
		c_sink: i64 = 0
		for _ in 0 ..< iters {
			c_sink += i64(_run_c_layout(rows))
		}
		c_dur := time.since(t1)

		o_us := time.duration_microseconds(o_dur) / f64(iters)
		c_us := time.duration_microseconds(c_dur) / f64(iters)
		fmt.printf(
			"rows=%d iters=%d odin_us=%.2f c_us=%.2f ratio=%.2fx cmds=%d/%d\n",
			rows,
			iters,
			o_us,
			c_us,
			o_us / c_us,
			o_sink / i64(iters),
			c_sink / i64(iters),
		)
	}

	clay.SetLayoutDimensions({3840, 2160})
	SetLayoutDimensions({3840, 2160})
	for _ in 0 ..< 20 {
		_ = _run_odin_4k_grid()
		_ = _run_c_4k_grid()
	}
	t0 := time.now()
	o_sink: i64 = 0
	for _ in 0 ..< iters {
		o_sink += i64(_run_odin_4k_grid())
	}
	o_dur := time.since(t0)
	t1 := time.now()
	c_sink: i64 = 0
	for _ in 0 ..< iters {
		c_sink += i64(_run_c_4k_grid())
	}
	c_dur := time.since(t1)
	o_us := time.duration_microseconds(o_dur) / f64(iters)
	c_us := time.duration_microseconds(c_dur) / f64(iters)
	fmt.printf(
		"4k_grid(144_cards) iters=%d odin_us=%.2f c_us=%.2f ratio=%.2fx cmds=%d/%d\n",
		iters,
		o_us,
		c_us,
		o_us / c_us,
		o_sink / i64(iters),
		c_sink / i64(iters),
	)
}
