shader_type canvas_item;
// 选专业界面入场遮罩：以光源为中心按角度揭开。
// reveal_deg 之前（<=）的角度已揭示（透明），之后的部分保持黑色。
// fade 为整体透明度，入场结束时整体淡出，露出底图剩余部分（地面等）。

uniform vec2 light_uv = vec2(0.5523, 0.8583); // 光源在 1280x720 中的 UV
uniform float reveal_deg = -180.0;             // 当前已揭示到的角度（0=正上，负=左）
uniform float fade = 1.0;                      // 遮罩整体强度 0~1

void fragment() {
	vec2 d = UV - light_uv;
	float ang;
	if (d.y < 0.0) {
		// 光源上方：0=正上，负=左，正=右
		ang = degrees(atan(d.x, -d.y));
	} else {
		// 光源下方（地面区域）：视为 ±180，最后整体淡出时才揭示
		ang = d.x >= 0.0 ? 180.0 : -180.0;
	}
	float covered = ang > reveal_deg ? 1.0 : 0.0;
	COLOR = vec4(0.0, 0.0, 0.0, covered * fade);
}
