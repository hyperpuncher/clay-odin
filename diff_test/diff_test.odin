package diff_test

import clay ".."
import "core:math"
import "core:testing"

@(private = "file")
_measure_text :: proc "c" (
	text: clay.StringSlice,
	config: ^clay.TextElementConfig,
	_: rawptr,
) -> clay.Dimensions {
	char_w := f32(config.fontSize) * 0.5
	w := f32(text.length) * char_w
	if text.length > 0 && config.letterSpacing > 0 {
		w += f32(text.length - 1) * f32(config.letterSpacing)
	}
	return {width = w, height = f32(config.fontSize)}
}

@(private = "file")
_f32_near :: proc(a, b: f32, eps: f32 = 0.001) -> bool {
	return math.abs(a - b) <= eps
}

@(private = "file")
_bbox_near :: proc(a, b: clay.BoundingBox) -> bool {
	return(
		_f32_near(a.x, b.x) &&
		_f32_near(a.y, b.y) &&
		_f32_near(a.width, b.width) &&
		_f32_near(a.height, b.height) \
	)
}

@(private = "file")
_slice_to_string :: proc(s: clay.StringSlice) -> string {
	if s.length <= 0 || s.chars == nil {
		return ""
	}
	return string(s.chars[:s.length])
}

@(private = "file")
_compare_commands :: proc(
	t: ^testing.T,
	odin_cmds: ^clay.ClayArray(clay.RenderCommand),
	c_cmds: ^clay.ClayArray(clay.RenderCommand),
	label: string,
) {
	testing.expectf(
		t,
		odin_cmds.length == c_cmds.length,
		"%s: command count mismatch: odin=%d c=%d",
		label,
		odin_cmds.length,
		c_cmds.length,
	)
	count := min(odin_cmds.length, c_cmds.length)
	for i in 0 ..< count {
		o := clay.RenderCommandArray_Get(odin_cmds, i)
		c := RenderCommandArray_Get(c_cmds, i)
		testing.expectf(
			t,
			o.commandType == c.commandType,
			"%s[%d]: type mismatch: odin=%v c=%v",
			label,
			i,
			o.commandType,
			c.commandType,
		)
		testing.expectf(
			t,
			o.zIndex == c.zIndex,
			"%s[%d]: zIndex mismatch: odin=%d c=%d",
			label,
			i,
			o.zIndex,
			c.zIndex,
		)
		testing.expectf(
			t,
			_bbox_near(o.boundingBox, c.boundingBox),
			"%s[%d] (%v): bbox mismatch: odin=%v c=%v",
			label,
			i,
			o.commandType,
			o.boundingBox,
			c.boundingBox,
		)
		#partial switch o.commandType {
		case .Rectangle:
			testing.expectf(
				t,
				o.renderData.rectangle == c.renderData.rectangle,
				"%s[%d]: rect data mismatch",
				label,
				i,
			)
		case .Border:
			testing.expectf(
				t,
				o.renderData.border == c.renderData.border,
				"%s[%d]: border data mismatch",
				label,
				i,
			)
		case .Text:
			os := _slice_to_string(o.renderData.text.stringContents)
			cs := _slice_to_string(c.renderData.text.stringContents)
			testing.expectf(t, os == cs, "%s[%d]: text mismatch: odin=%q c=%q", label, i, os, cs)
			testing.expectf(
				t,
				o.renderData.text.textColor == c.renderData.text.textColor,
				"%s[%d]: text color mismatch",
				label,
				i,
			)
			testing.expectf(
				t,
				o.renderData.text.fontSize == c.renderData.text.fontSize,
				"%s[%d]: font size mismatch",
				label,
				i,
			)
		case .ScissorStart:
			testing.expectf(
				t,
				o.renderData.clip == c.renderData.clip,
				"%s[%d]: clip mismatch",
				label,
				i,
			)
		case .OverlayColorStart:
			testing.expectf(
				t,
				o.renderData.overlayColor == c.renderData.overlayColor,
				"%s[%d]: overlay mismatch",
				label,
				i,
			)
		case .Image:
			testing.expectf(
				t,
				o.renderData.image == c.renderData.image,
				"%s[%d]: image mismatch",
				label,
				i,
			)
		case .Custom:
			testing.expectf(
				t,
				o.renderData.custom == c.renderData.custom,
				"%s[%d]: custom mismatch",
				label,
				i,
			)
		}
	}
}

@(private = "file")
_Pair :: struct {
	odin_mem: []u8,
	c_mem:    []u8,
}

@(private = "file")
_init_pair :: proc(t: ^testing.T, dims: clay.Dimensions) -> _Pair {
	odin_mem := make([]u8, clay.MinMemorySize())
	c_mem := make([]u8, MinMemorySize())

	o_arena := clay.CreateArenaWithCapacityAndMemory(uint(len(odin_mem)), raw_data(odin_mem))
	c_arena := CreateArenaWithCapacityAndMemory(uint(len(c_mem)), raw_data(c_mem))

	o_ctx := clay.Initialize(o_arena, dims, {})
	c_ctx := Initialize(c_arena, dims, {})
	testing.expect(t, o_ctx != nil && c_ctx != nil)

	clay.SetMeasureTextFunction(_measure_text, nil)
	SetMeasureTextFunction(_measure_text, nil)
	return {odin_mem, c_mem}
}

@(private = "file")
_destroy_pair :: proc(p: _Pair) {
	clay.SetCurrentContext(nil)
	SetCurrentContext(nil)
	delete(p.odin_mem)
	delete(p.c_mem)
}

@(test)
diff_dashboard_layout :: proc(t: ^testing.T) {
	p := _init_pair(t, {1280, 720})
	defer _destroy_pair(p)

	// Odin
	clay.BeginLayout()
	if clay.UI(clay.ID("Root"))(
	{
		layout = {
			sizing = {clay.SizingGrow({}), clay.SizingGrow({})},
			padding = clay.PaddingAll(16),
			childGap = 16,
		},
		backgroundColor = {20, 20, 24, 255},
	},
	) {
		if clay.UI(clay.ID("Sidebar"))(
		{
			layout = {
				sizing = {clay.SizingFixed(240), clay.SizingGrow({})},
				padding = clay.PaddingAll(12),
				childGap = 8,
				layoutDirection = .TopToBottom,
			},
			backgroundColor = {30, 30, 36, 255},
			cornerRadius = clay.CornerRadiusAll(8),
			border = {color = {80, 80, 90, 255}, width = clay.BorderAll(1)},
		},
		) {
			for i in u32(0) ..< 5 {
				if clay.UI(clay.ID("Nav", i))(
				{
					layout = {
						sizing = {clay.SizingGrow({}), clay.SizingFixed(36)},
						padding = {10, 10, 0, 0},
						childAlignment = {y = .Center},
					},
					backgroundColor = {50, 50, 60, 255},
					cornerRadius = clay.CornerRadiusAll(4),
				},
				) {
					clay.Text("Nav Item", {fontSize = 14, textColor = {240, 240, 245, 255}})
				}
			}
		}
		if clay.UI(clay.ID("Content"))(
		{
			layout = {
				sizing = {clay.SizingGrow({}), clay.SizingGrow({})},
				layoutDirection = .TopToBottom,
				childGap = 12,
			},
		},
		) {
			if clay.UI(clay.ID("Header"))(
			{
				layout = {
					sizing = {clay.SizingGrow({}), clay.SizingPercent(0.15)},
					childAlignment = {.Center, .Center},
				},
				backgroundColor = {45, 45, 55, 255},
			},
			) {
				clay.Text("Dashboard Header", {fontSize = 20, textColor = {255, 255, 255, 255}})
			}
			if clay.UI(clay.ID("Row"))(
			{layout = {sizing = {clay.SizingGrow({}), clay.SizingGrow({})}, childGap = 12}},
			) {
				if clay.UI(clay.ID("CardA"))(
				{
					layout = {
						sizing = {clay.SizingGrow({min = 100, max = 350}), clay.SizingGrow({})},
						padding = clay.PaddingAll(12),
						layoutDirection = .TopToBottom,
					},
					backgroundColor = {35, 40, 50, 255},
				},
				) {
					clay.Text(
						"This is a longer paragraph of text that should wrap cleanly inside CardA with exact line breaks.",
						{
							fontSize = 16,
							textColor = {220, 220, 230, 255},
							wrapMode = .Words,
							textAlignment = .Left,
						},
					)
				}
				if clay.UI(clay.ID("CardB"))(
				{
					layout = {
						sizing = {clay.SizingGrow({}), clay.SizingGrow({})},
						padding = clay.PaddingAll(12),
						layoutDirection = .TopToBottom,
					},
					backgroundColor = {40, 35, 50, 255},
					overlayColor = {255, 255, 255, 16},
				},
				) {
					clay.Text(
						"Line 1\nLine 2 centered\nLine 3",
						{
							fontSize = 14,
							textColor = {255, 255, 255, 255},
							wrapMode = .Words,
							textAlignment = .Center,
							lineHeight = 22,
						},
					)
				}
			}
		}
	}
	o_cmds := clay.EndLayout(0)

	// C
	BeginLayout()
	if c_ui(c_id("Root"))(
	{
		layout = {
			sizing = {clay.SizingGrow({}), clay.SizingGrow({})},
			padding = clay.PaddingAll(16),
			childGap = 16,
		},
		backgroundColor = {20, 20, 24, 255},
	},
	) {
		if c_ui(c_id("Sidebar"))(
		{
			layout = {
				sizing = {clay.SizingFixed(240), clay.SizingGrow({})},
				padding = clay.PaddingAll(12),
				childGap = 8,
				layoutDirection = .TopToBottom,
			},
			backgroundColor = {30, 30, 36, 255},
			cornerRadius = clay.CornerRadiusAll(8),
			border = {color = {80, 80, 90, 255}, width = clay.BorderAll(1)},
		},
		) {
			for i in u32(0) ..< 5 {
				if c_ui(c_id("Nav", i))(
				{
					layout = {
						sizing = {clay.SizingGrow({}), clay.SizingFixed(36)},
						padding = {10, 10, 0, 0},
						childAlignment = {y = .Center},
					},
					backgroundColor = {50, 50, 60, 255},
					cornerRadius = clay.CornerRadiusAll(4),
				},
				) {
					c_text("Nav Item", {fontSize = 14, textColor = {240, 240, 245, 255}})
				}
			}
		}
		if c_ui(c_id("Content"))(
		{
			layout = {
				sizing = {clay.SizingGrow({}), clay.SizingGrow({})},
				layoutDirection = .TopToBottom,
				childGap = 12,
			},
		},
		) {
			if c_ui(c_id("Header"))(
			{
				layout = {
					sizing = {clay.SizingGrow({}), clay.SizingPercent(0.15)},
					childAlignment = {.Center, .Center},
				},
				backgroundColor = {45, 45, 55, 255},
			},
			) {
				c_text("Dashboard Header", {fontSize = 20, textColor = {255, 255, 255, 255}})
			}
			if c_ui(c_id("Row"))(
			{layout = {sizing = {clay.SizingGrow({}), clay.SizingGrow({})}, childGap = 12}},
			) {
				if c_ui(c_id("CardA"))(
				{
					layout = {
						sizing = {clay.SizingGrow({min = 100, max = 350}), clay.SizingGrow({})},
						padding = clay.PaddingAll(12),
						layoutDirection = .TopToBottom,
					},
					backgroundColor = {35, 40, 50, 255},
				},
				) {
					c_text(
						"This is a longer paragraph of text that should wrap cleanly inside CardA with exact line breaks.",
						{
							fontSize = 16,
							textColor = {220, 220, 230, 255},
							wrapMode = .Words,
							textAlignment = .Left,
						},
					)
				}
				if c_ui(c_id("CardB"))(
				{
					layout = {
						sizing = {clay.SizingGrow({}), clay.SizingGrow({})},
						padding = clay.PaddingAll(12),
						layoutDirection = .TopToBottom,
					},
					backgroundColor = {40, 35, 50, 255},
					overlayColor = {255, 255, 255, 16},
				},
				) {
					c_text(
						"Line 1\nLine 2 centered\nLine 3",
						{
							fontSize = 14,
							textColor = {255, 255, 255, 255},
							wrapMode = .Words,
							textAlignment = .Center,
							lineHeight = 22,
						},
					)
				}
			}
		}
	}
	c_cmds := EndLayout(0)

	_compare_commands(t, &o_cmds, &c_cmds, "dashboard")
}

@(test)
diff_floating_scroll_aspect_shrink :: proc(t: ^testing.T) {
	p := _init_pair(t, {600, 400})
	defer _destroy_pair(p)

	dummy_img := 42
	dummy_custom := 99

	run_odin := proc(img, cust: rawptr) -> clay.ClayArray(clay.RenderCommand) {
		clay.BeginLayout()
		if clay.UI(clay.ID("Main"))(
		{
			layout = {
				sizing = {clay.SizingGrow({}), clay.SizingGrow({})},
				layoutDirection = .TopToBottom,
				childGap = 10,
				padding = clay.PaddingAll(10),
			},
			backgroundColor = {10, 10, 10, 255},
		},
		) {
			// Shrinking row
			if clay.UI(clay.ID("ShrinkRow"))(
			{layout = {sizing = {clay.SizingFixed(200), clay.SizingFixed(60)}, childGap = 8}},
			) {
				if clay.UI(clay.ID("S1"))(
				{
					layout = {sizing = {clay.SizingFit({min = 40}), clay.SizingGrow({})}},
					backgroundColor = {100, 50, 50, 255},
				},
				) {
					clay.Text("LongTextItemOne", {fontSize = 16, textColor = {255, 255, 255, 255}})
				}
				if clay.UI(clay.ID("S2"))(
				{
					layout = {sizing = {clay.SizingFit({min = 40}), clay.SizingGrow({})}},
					backgroundColor = {50, 100, 50, 255},
				},
				) {
					clay.Text("LongTextItemTwo", {fontSize = 16, textColor = {255, 255, 255, 255}})
				}
			}
			// Aspect ratio image + custom
			if clay.UI(clay.ID("ImgBox"))(
			{
				layout = {sizing = {clay.SizingFixed(160), clay.SizingFit({})}},
				aspectRatio = {aspectRatio = 16.0 / 9.0},
				image = {imageData = img},
			},
			) {}
			if clay.UI(clay.ID("CustomBox"))(
			{
				layout = {sizing = {clay.SizingFixed(80), clay.SizingFixed(40)}},
				custom = {customData = cust},
			},
			) {}
			// Scroll container + floating tooltip
			if clay.UI(clay.ID("Scroll"))(
			{
				layout = {
					sizing = {clay.SizingGrow({}), clay.SizingGrow({})},
					layoutDirection = .TopToBottom,
					childGap = 4,
				},
				clip = {vertical = true, childOffset = clay.GetScrollOffset()},
				backgroundColor = {25, 25, 25, 255},
			},
			) {
				for i in u32(0) ..< 12 {
					if clay.UI(clay.ID("Row", i))(
					{
						layout = {sizing = {clay.SizingGrow({}), clay.SizingFixed(40)}},
						backgroundColor = {60, 60, 70, 255},
					},
					) {}
				}
				if clay.UI(clay.ID("Tooltip"))(
				{
					layout = {sizing = {clay.SizingFixed(120), clay.SizingFixed(30)}},
					backgroundColor = {220, 180, 40, 255},
					floating = {
						attachTo = .Parent,
						attachment = {element = .RightBottom, parent = .RightTop},
						offset = {-8, 8},
						expand = {4, 4},
						zIndex = 5,
						clipTo = .AttachedParent,
					},
				},
				) {}
			}
		}
		return clay.EndLayout(0)
	}

	run_c := proc(img, cust: rawptr) -> clay.ClayArray(clay.RenderCommand) {
		BeginLayout()
		if c_ui(c_id("Main"))(
		{
			layout = {
				sizing = {clay.SizingGrow({}), clay.SizingGrow({})},
				layoutDirection = .TopToBottom,
				childGap = 10,
				padding = clay.PaddingAll(10),
			},
			backgroundColor = {10, 10, 10, 255},
		},
		) {
			if c_ui(c_id("ShrinkRow"))(
			{layout = {sizing = {clay.SizingFixed(200), clay.SizingFixed(60)}, childGap = 8}},
			) {
				if c_ui(c_id("S1"))(
				{
					layout = {sizing = {clay.SizingFit({min = 40}), clay.SizingGrow({})}},
					backgroundColor = {100, 50, 50, 255},
				},
				) {
					c_text("LongTextItemOne", {fontSize = 16, textColor = {255, 255, 255, 255}})
				}
				if c_ui(c_id("S2"))(
				{
					layout = {sizing = {clay.SizingFit({min = 40}), clay.SizingGrow({})}},
					backgroundColor = {50, 100, 50, 255},
				},
				) {
					c_text("LongTextItemTwo", {fontSize = 16, textColor = {255, 255, 255, 255}})
				}
			}
			if c_ui(c_id("ImgBox"))(
			{
				layout = {sizing = {clay.SizingFixed(160), clay.SizingFit({})}},
				aspectRatio = {aspectRatio = 16.0 / 9.0},
				image = {imageData = img},
			},
			) {}
			if c_ui(c_id("CustomBox"))(
			{
				layout = {sizing = {clay.SizingFixed(80), clay.SizingFixed(40)}},
				custom = {customData = cust},
			},
			) {}
			if c_ui(c_id("Scroll"))(
			{
				layout = {
					sizing = {clay.SizingGrow({}), clay.SizingGrow({})},
					layoutDirection = .TopToBottom,
					childGap = 4,
				},
				clip = {vertical = true, childOffset = GetScrollOffset()},
				backgroundColor = {25, 25, 25, 255},
			},
			) {
				for i in u32(0) ..< 12 {
					if c_ui(c_id("Row", i))(
					{
						layout = {sizing = {clay.SizingGrow({}), clay.SizingFixed(40)}},
						backgroundColor = {60, 60, 70, 255},
					},
					) {}
				}
				if c_ui(c_id("Tooltip"))(
				{
					layout = {sizing = {clay.SizingFixed(120), clay.SizingFixed(30)}},
					backgroundColor = {220, 180, 40, 255},
					floating = {
						attachTo = .Parent,
						attachment = {element = .RightBottom, parent = .RightTop},
						offset = {-8, 8},
						expand = {4, 4},
						zIndex = 5,
						clipTo = .AttachedParent,
					},
				},
				) {}
			}
		}
		return EndLayout(0)
	}

	// Frame 1
	o1 := run_odin(&dummy_img, &dummy_custom)
	c1 := run_c(&dummy_img, &dummy_custom)
	_compare_commands(t, &o1, &c1, "frame1")

	// Pointer + scroll update
	clay.SetPointerState({100, 300}, false)
	SetPointerState({100, 300}, false)
	testing.expect_value(t, clay.PointerOver(clay.ID("Scroll")), PointerOver(c_id("Scroll")))

	clay.UpdateScrollContainers(false, {0, -8}, 0.016)
	UpdateScrollContainers(false, {0, -8}, 0.016)

	// Frame 2 after scroll
	o2 := run_odin(&dummy_img, &dummy_custom)
	c2 := run_c(&dummy_img, &dummy_custom)
	_compare_commands(t, &o2, &c2, "frame2_scrolled")
}

@(test)
diff_transitions :: proc(t: ^testing.T) {
	p := _init_pair(t, {500, 400})
	defer _destroy_pair(p)

	run_frame := proc(
		wide: bool,
		dt: f32,
	) -> (
		clay.ClayArray(clay.RenderCommand),
		clay.ClayArray(clay.RenderCommand),
	) {
		w := f32(300) if wide else f32(100)
		col := clay.Color{200, 80, 40, 255} if wide else clay.Color{40, 80, 200, 255}

		clay.BeginLayout()
		if clay.UI(clay.ID("Box"))(
		{
			layout = {sizing = {clay.SizingFixed(w), clay.SizingFixed(80)}},
			backgroundColor = col,
			transition = {
				handler = clay.EaseOut,
				duration = 0.5,
				properties = {.Width, .BackgroundColor},
			},
		},
		) {}
		oc := clay.EndLayout(dt)

		BeginLayout()
		if c_ui(c_id("Box"))(
		{
			layout = {sizing = {clay.SizingFixed(w), clay.SizingFixed(80)}},
			backgroundColor = col,
			transition = {
				handler = EaseOut,
				duration = 0.5,
				properties = {.Width, .BackgroundColor},
			},
		},
		) {}
		cc := EndLayout(dt)
		return oc, cc
	}

	o0, c0 := run_frame(false, 0.016)
	_compare_commands(t, &o0, &c0, "trans_frame0")
	o1, c1 := run_frame(true, 0.1)
	_compare_commands(t, &o1, &c1, "trans_frame1")
	o2, c2 := run_frame(true, 0.2)
	_compare_commands(t, &o2, &c2, "trans_frame2")
	o3, c3 := run_frame(true, 0.3)
	_compare_commands(t, &o3, &c3, "trans_frame3")
}

@(test)
diff_stress_large_tree_and_text_cache_churn :: proc(t: ^testing.T) {
	p := _init_pair(t, {1920, 1080})
	defer _destroy_pair(p)

	// Run 6 frames with dynamic strings to exercise hash map pruning and text cache generation eviction (>2 frames).
	labels := [6]string {
		"Dynamic frame zero text with multiple words that wrap cleanly",
		"Dynamic frame one text with different words to churn cache",
		"Dynamic frame two text exercising eviction threshold",
		"Dynamic frame three text triggering stale word freelist reuse",
		"Dynamic frame four text verifying freelist integrity",
		"Dynamic frame five text final parity check",
	}

	for frame in 0 ..< 6 {
		clay.BeginLayout()
		if clay.UI(clay.ID("StressRoot"))(
		{
			layout = {
				sizing = {clay.SizingGrow({}), clay.SizingGrow({})},
				layoutDirection = .TopToBottom,
				padding = clay.PaddingAll(8),
				childGap = 4,
			},
			backgroundColor = {12, 12, 16, 255},
		},
		) {
			for row in u32(0) ..< 150 {
				if clay.UI(clay.ID("SRow", row))(
				{
					layout = {
						sizing = {clay.SizingGrow({}), clay.SizingFit({})},
						childGap = 6,
						padding = {4, 4, 2, 2},
					},
					backgroundColor = {24, 24, 30, 255},
				},
				) {
					if clay.UI()(
					{
						layout = {sizing = {clay.SizingFixed(32), clay.SizingFixed(32)}},
						backgroundColor = {80, 90, 120, 255},
					},
					) {}
					if clay.UI()({layout = {sizing = {clay.SizingGrow({}), clay.SizingFit({})}}}) {
						clay.TextDynamic(
							labels[(frame + int(row)) % len(labels)],
							{fontSize = 14, textColor = {230, 230, 235, 255}, wrapMode = .Words},
						)
					}
					if clay.UI()(
					{
						layout = {sizing = {clay.SizingPercent(0.1), clay.SizingFixed(20)}},
						backgroundColor = {50, 60, 70, 255},
					},
					) {}
				}
			}
		}
		oc := clay.EndLayout(0.016)

		BeginLayout()
		if c_ui(c_id("StressRoot"))(
		{
			layout = {
				sizing = {clay.SizingGrow({}), clay.SizingGrow({})},
				layoutDirection = .TopToBottom,
				padding = clay.PaddingAll(8),
				childGap = 4,
			},
			backgroundColor = {12, 12, 16, 255},
		},
		) {
			for row in u32(0) ..< 150 {
				if c_ui(c_id("SRow", row))(
				{
					layout = {
						sizing = {clay.SizingGrow({}), clay.SizingFit({})},
						childGap = 6,
						padding = {4, 4, 2, 2},
					},
					backgroundColor = {24, 24, 30, 255},
				},
				) {
					if c_ui()(
					{
						layout = {sizing = {clay.SizingFixed(32), clay.SizingFixed(32)}},
						backgroundColor = {80, 90, 120, 255},
					},
					) {}
					if c_ui()({layout = {sizing = {clay.SizingGrow({}), clay.SizingFit({})}}}) {
						c_text(
							labels[(frame + int(row)) % len(labels)],
							{fontSize = 14, textColor = {230, 230, 235, 255}, wrapMode = .Words},
						)
					}
					if c_ui()(
					{
						layout = {sizing = {clay.SizingPercent(0.1), clay.SizingFixed(20)}},
						backgroundColor = {50, 60, 70, 255},
					},
					) {}
				}
			}
		}
		cc := EndLayout(0.016)

		_compare_commands(t, &oc, &cc, "stress_churn")
	}
}

@(test)
diff_drag_scroll_momentum :: proc(t: ^testing.T) {
	p := _init_pair(t, {400, 300})
	defer _destroy_pair(p)

	build_both := proc(
	) -> (
		clay.ClayArray(clay.RenderCommand),
		clay.ClayArray(clay.RenderCommand),
	) {
		clay.BeginLayout()
		if clay.UI(clay.ID("DragScroll"))(
		{
			layout = {
				sizing = {clay.SizingFixed(400), clay.SizingFixed(300)},
				layoutDirection = .TopToBottom,
				childGap = 4,
			},
			clip = {vertical = true, childOffset = clay.GetScrollOffset()},
		},
		) {
			for i in u32(0) ..< 30 {
				if clay.UI(clay.ID("DItem", i))(
				{
					layout = {sizing = {clay.SizingGrow({}), clay.SizingFixed(40)}},
					backgroundColor = {40, 40, 50, 255},
				},
				) {}
			}
		}
		oc := clay.EndLayout(0.016)

		BeginLayout()
		if c_ui(c_id("DragScroll"))(
		{
			layout = {
				sizing = {clay.SizingFixed(400), clay.SizingFixed(300)},
				layoutDirection = .TopToBottom,
				childGap = 4,
			},
			clip = {vertical = true, childOffset = GetScrollOffset()},
		},
		) {
			for i in u32(0) ..< 30 {
				if c_ui(c_id("DItem", i))(
				{
					layout = {sizing = {clay.SizingGrow({}), clay.SizingFixed(40)}},
					backgroundColor = {40, 40, 50, 255},
				},
				) {}
			}
		}
		cc := EndLayout(0.016)
		return oc, cc
	}

	// Press, drag up across 5 frames, then release and let momentum decay for 10 frames.
	_, _ = build_both()
	for step in 0 ..< 5 {
		y := f32(250 - step * 30)
		clay.SetPointerState({200, y}, true)
		SetPointerState({200, y}, true)
		clay.UpdateScrollContainers(true, {}, 0.016)
		UpdateScrollContainers(true, {}, 0.016)
		oc, cc := build_both()
		_compare_commands(t, &oc, &cc, "drag_step")
	}
	for _ in 0 ..< 10 {
		clay.SetPointerState({200, 100}, false)
		SetPointerState({200, 100}, false)
		clay.UpdateScrollContainers(true, {}, 0.016)
		UpdateScrollContainers(true, {}, 0.016)
		oc, cc := build_both()
		_compare_commands(t, &oc, &cc, "momentum_step")
	}
}
