#!/usr/bin/env bash
#
# Generates the WindBlows window decoration (an Aurorae theme):
#   decoration.svg  frame, glass title bar, drop shadow, blur mask
#   minimize/maximize/restore/close.svg  title bar buttons
#   WindBlowsrc  sizes and text colours
#
# Windows 7 gives it the glass (translucent, blurred title bar, edge
# highlight, buttons hanging from the top edge with rounded lower corners).
# Windows 8.1 gives it the flatness (square corners, solid colours, no gloss,
# thin glyphs, centred title, a red close button that is always red).
#
# Usage: tools/make-aurorae.sh [output-dir]
set -euo pipefail

OUT="${1:-$(dirname "$0")/../system_files/usr/share/aurorae/themes/WindBlows}"
mkdir -p "$OUT"

# ---- geometry (pixels at 100% scale) ----------------------------------------
PL=14; PR=14; PT=10; PB=18      # shadow padding around the frame
BL=5;  BR=5;  BB=5              # side and bottom borders
TET=1; TH=24; TEB=3             # title: edge above, text row, edge below
TOP=$((TET + TH + TEB))         # whole title bar = 28
EW=10; EH=10                    # size of stretchable edge pieces
MAXH=$((TH + 2))                # maximized title bar (no edge above)

BTN_W=28; CLOSE_W=48; BTN_H=21

# ---- colours ------------------------------------------------------------------
GLASS_A="#86b4e2"; GLASS_A_OP=0.74     # active title bar glass (sky blue)
GLASS_I="#d5dde6"; GLASS_I_OP=0.82     # inactive (frosted grey)
EDGE_A="#173452"; EDGE_A_OP=0.80       # 1px outline
EDGE_I="#000000"; EDGE_I_OP=0.28
HI_OP_TOP=0.55; HI_OP_SIDE=0.30        # white edge highlight (the "glass" lip)
INNER_A_OP=0.28; INNER_I_OP=0.16       # line where the window content starts
SHADOW_A=0.34; SHADOW_I=0.18           # shadow strength at the frame edge

rect() { # x y w h fill [opacity]
    printf '    <rect x="%s" y="%s" width="%s" height="%s" fill="%s"%s/>\n' \
        "$1" "$2" "$3" "$4" "$5" "${6:+ fill-opacity=\"$6\"}"
}
bounds() { printf '    <rect x="%s" y="%s" width="%s" height="%s" fill="none"/>\n' "$@"; }
open_el() { printf '  <g id="%s">\n' "$1"; }
close_el() { printf '  </g>\n'; }

shadow_defs() { # prefix strength
    local p="$1" s="$2"
    local s3 s7; s3=$(awk -v s="$s" 'BEGIN{printf "%.3f", s*0.3}'); s7=$(awk -v s="$s" 'BEGIN{printf "%.3f", s*0.7}')
    local stops_out_in="<stop offset=\"0\" stop-color=\"#000\" stop-opacity=\"0\"/><stop offset=\"0.5\" stop-color=\"#000\" stop-opacity=\"$s3\"/><stop offset=\"0.8\" stop-color=\"#000\" stop-opacity=\"$s7\"/><stop offset=\"1\" stop-color=\"#000\" stop-opacity=\"$s\"/>"
    local stops_in_out="<stop offset=\"0\" stop-color=\"#000\" stop-opacity=\"$s\"/><stop offset=\"0.2\" stop-color=\"#000\" stop-opacity=\"$s7\"/><stop offset=\"0.5\" stop-color=\"#000\" stop-opacity=\"$s3\"/><stop offset=\"1\" stop-color=\"#000\" stop-opacity=\"0\"/>"
    printf '    <linearGradient id="%s-t" x1="0" y1="0" x2="0" y2="1">%s</linearGradient>\n' "$p" "$stops_out_in"
    printf '    <linearGradient id="%s-b" x1="0" y1="1" x2="0" y2="0">%s</linearGradient>\n' "$p" "$stops_out_in"
    printf '    <linearGradient id="%s-l" x1="0" y1="0" x2="1" y2="0">%s</linearGradient>\n' "$p" "$stops_out_in"
    printf '    <linearGradient id="%s-r" x1="1" y1="0" x2="0" y2="0">%s</linearGradient>\n' "$p" "$stops_out_in"
    printf '    <radialGradient id="%s-tl" cx="1" cy="1" r="1" fx="1" fy="1">%s</radialGradient>\n' "$p" "$stops_in_out"
    printf '    <radialGradient id="%s-tr" cx="0" cy="1" r="1" fx="0" fy="1">%s</radialGradient>\n' "$p" "$stops_in_out"
    printf '    <radialGradient id="%s-bl" cx="1" cy="0" r="1" fx="1" fy="0">%s</radialGradient>\n' "$p" "$stops_in_out"
    printf '    <radialGradient id="%s-br" cx="0" cy="0" r="1" fx="0" fy="0">%s</radialGradient>\n' "$p" "$stops_in_out"
}

# frame PREFIX OX OY KIND(active|inactive|mask) -- the nine pieces of a frame
frame() {
    local pre="$1" ox="$2" oy="$3" kind="$4"
    local glass glass_op edge edge_op inner_op sh hi_t hi_s
    case "$kind" in
        active)   glass=$GLASS_A; glass_op=$GLASS_A_OP; edge=$EDGE_A; edge_op=$EDGE_A_OP; inner_op=$INNER_A_OP; sh=shA; hi_t=$HI_OP_TOP; hi_s=$HI_OP_SIDE ;;
        inactive) glass=$GLASS_I; glass_op=$GLASS_I_OP; edge=$EDGE_I; edge_op=$EDGE_I_OP; inner_op=$INNER_I_OP; sh=shI; hi_t=$HI_OP_TOP; hi_s=$HI_OP_SIDE ;;
        mask)     glass="#000000"; glass_op="" ;;
    esac
    local m=0; [[ "$kind" == mask ]] && m=1
    # column x origins and row y origins (pieces laid out with gaps)
    local cx0=$ox cx1=$((ox + PL + BL + 6)) cx2=$((ox + PL + BL + 6 + EW + 6))
    local ry0=$oy ry1=$((oy + PT + TOP + 6)) ry2=$((oy + PT + TOP + 6 + EH + 6))

    # topleft: (PL+BL) x (PT+TOP)
    local x=$cx0 y=$ry0
    open_el "$pre-topleft"; bounds $x $y $((PL+BL)) $((PT+TOP))
    if ((m)); then rect $((x+PL)) $((y+PT)) $BL $TOP "$glass"; else
        rect $x $y $PL $PT "url(#$sh-tl)"; rect $((x+PL)) $y $BL $PT "url(#$sh-t)"; rect $x $((y+PT)) $PL $TOP "url(#$sh-l)"
        rect $((x+PL)) $((y+PT)) $BL $TOP "$glass" "$glass_op"
        rect $((x+PL)) $((y+PT)) $BL 1 "$edge" "$edge_op"; rect $((x+PL)) $((y+PT+1)) 1 $((TOP-1)) "$edge" "$edge_op"
        rect $((x+PL+1)) $((y+PT+1)) $((BL-1)) 1 "#ffffff" "$hi_t"; rect $((x+PL+1)) $((y+PT+2)) 1 $((TOP-2)) "#ffffff" "$hi_s"
        rect $((x+PL+BL-1)) $((y+PT+TOP-1)) 1 1 "#000000" "$inner_op"
    fi; close_el

    # top: EW x (PT+TOP)
    x=$cx1; y=$ry0
    open_el "$pre-top"; bounds $x $y $EW $((PT+TOP))
    if ((m)); then rect $x $((y+PT)) $EW $TOP "$glass"; else
        rect $x $y $EW $PT "url(#$sh-t)"
        rect $x $((y+PT)) $EW $TOP "$glass" "$glass_op"
        rect $x $((y+PT)) $EW 1 "$edge" "$edge_op"
        rect $x $((y+PT+1)) $EW 1 "#ffffff" "$hi_t"
        rect $x $((y+PT+TOP-1)) $EW 1 "#000000" "$inner_op"
    fi; close_el

    # topright: (BR+PR) x (PT+TOP)
    x=$cx2; y=$ry0
    open_el "$pre-topright"; bounds $x $y $((BR+PR)) $((PT+TOP))
    if ((m)); then rect $x $((y+PT)) $BR $TOP "$glass"; else
        rect $((x+BR)) $y $PR $PT "url(#$sh-tr)"; rect $x $y $BR $PT "url(#$sh-t)"; rect $((x+BR)) $((y+PT)) $PR $TOP "url(#$sh-r)"
        rect $x $((y+PT)) $BR $TOP "$glass" "$glass_op"
        rect $x $((y+PT)) $BR 1 "$edge" "$edge_op"; rect $((x+BR-1)) $((y+PT+1)) 1 $((TOP-1)) "$edge" "$edge_op"
        rect $x $((y+PT+1)) $((BR-1)) 1 "#ffffff" "$hi_t"; rect $((x+BR-2)) $((y+PT+2)) 1 $((TOP-2)) "#ffffff" "$hi_s"
        rect $x $((y+PT+TOP-1)) 1 1 "#000000" "$inner_op"
    fi; close_el

    # left: (PL+BL) x EH
    x=$cx0; y=$ry1
    open_el "$pre-left"; bounds $x $y $((PL+BL)) $EH
    if ((m)); then rect $((x+PL)) $y $BL $EH "$glass"; else
        rect $x $y $PL $EH "url(#$sh-l)"
        rect $((x+PL)) $y $BL $EH "$glass" "$glass_op"
        rect $((x+PL)) $y 1 $EH "$edge" "$edge_op"
        rect $((x+PL+1)) $y 1 $EH "#ffffff" "$hi_s"
        rect $((x+PL+BL-1)) $y 1 $EH "#000000" "$inner_op"
    fi; close_el

    # center: EW x EH (sits under the window content)
    x=$cx1; y=$ry1
    open_el "$pre-center"; bounds $x $y $EW $EH
    if ((m)); then rect $x $y $EW $EH "$glass"; else rect $x $y $EW $EH "$glass" "$glass_op"; fi
    close_el

    # right: (BR+PR) x EH
    x=$cx2; y=$ry1
    open_el "$pre-right"; bounds $x $y $((BR+PR)) $EH
    if ((m)); then rect $x $y $BR $EH "$glass"; else
        rect $((x+BR)) $y $PR $EH "url(#$sh-r)"
        rect $x $y $BR $EH "$glass" "$glass_op"
        rect $((x+BR-1)) $y 1 $EH "$edge" "$edge_op"
        rect $((x+BR-2)) $y 1 $EH "#ffffff" "$hi_s"
        rect $x $y 1 $EH "#000000" "$inner_op"
    fi; close_el

    # bottomleft: (PL+BL) x (BB+PB)
    x=$cx0; y=$ry2
    open_el "$pre-bottomleft"; bounds $x $y $((PL+BL)) $((BB+PB))
    if ((m)); then rect $((x+PL)) $y $BL $BB "$glass"; else
        rect $x $y $PL $BB "url(#$sh-l)"; rect $x $((y+BB)) $PL $PB "url(#$sh-bl)"; rect $((x+PL)) $((y+BB)) $BL $PB "url(#$sh-b)"
        rect $((x+PL)) $y $BL $BB "$glass" "$glass_op"
        rect $((x+PL)) $y 1 $BB "$edge" "$edge_op"; rect $((x+PL+1)) $((y+BB-1)) $((BL-1)) 1 "$edge" "$edge_op"
        rect $((x+PL+1)) $y 1 $((BB-1)) "#ffffff" "$hi_s"
        rect $((x+PL+BL-1)) $y 1 1 "#000000" "$inner_op"
    fi; close_el

    # bottom: EW x (BB+PB)
    x=$cx1; y=$ry2
    open_el "$pre-bottom"; bounds $x $y $EW $((BB+PB))
    if ((m)); then rect $x $y $EW $BB "$glass"; else
        rect $x $((y+BB)) $EW $PB "url(#$sh-b)"
        rect $x $y $EW $BB "$glass" "$glass_op"
        rect $x $y $EW 1 "#000000" "$inner_op"
        rect $x $((y+BB-1)) $EW 1 "$edge" "$edge_op"
    fi; close_el

    # bottomright: (BR+PR) x (BB+PB)
    x=$cx2; y=$ry2
    open_el "$pre-bottomright"; bounds $x $y $((BR+PR)) $((BB+PB))
    if ((m)); then rect $x $y $BR $BB "$glass"; else
        rect $((x+BR)) $y $PR $BB "url(#$sh-r)"; rect $((x+BR)) $((y+BB)) $PR $PB "url(#$sh-br)"; rect $x $((y+BB)) $BR $PB "url(#$sh-b)"
        rect $x $y $BR $BB "$glass" "$glass_op"
        rect $((x+BR-1)) $y 1 $BB "$edge" "$edge_op"; rect $x $((y+BB-1)) $((BR-1)) 1 "$edge" "$edge_op"
        rect $((x+BR-2)) $y 1 $((BB-1)) "#ffffff" "$hi_s"
        rect $x $y 1 1 "#000000" "$inner_op"
    fi; close_el
}

maximized() { # PREFIX OX OY KIND
    local pre="$1" ox="$2" oy="$3" kind="$4" glass glass_op inner_op
    if [[ "$kind" == active ]]; then glass=$GLASS_A; glass_op=$GLASS_A_OP; inner_op=$INNER_A_OP
    else glass=$GLASS_I; glass_op=$GLASS_I_OP; inner_op=$INNER_I_OP; fi
    open_el "$pre-center"; bounds $ox $oy $EW $MAXH
    rect $ox $oy $EW $MAXH "$glass" "$glass_op"
    rect $ox $((oy+1)) $EW 1 "#ffffff" 0.35
    rect $ox $((oy+MAXH-1)) $EW 1 "#000000" "$inner_op"
    close_el
}

BLOCK=$((PL + BL + 6 + EW + 6 + BR + PR + 20))
{
    echo '<?xml version="1.0" encoding="UTF-8"?>'
    echo '<!-- WindBlows window decoration. Generated by tools/make-aurorae.sh; edit that, not this. -->'
    printf '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">\n' \
        $((BLOCK * 5)) 120 $((BLOCK * 5)) 120
    echo '  <defs>'
    shadow_defs shA "$SHADOW_A"
    shadow_defs shI "$SHADOW_I"
    echo '  </defs>'
    echo '  <rect id="hint-stretch-borders" x="0" y="112" width="4" height="4" fill="none"/>'
    frame decoration 0 0 active
    frame decoration-inactive $BLOCK 0 inactive
    frame mask $((BLOCK * 2)) 0 mask
    maximized decoration-maximized $((BLOCK * 3)) 0 active
    maximized decoration-maximized-inactive $((BLOCK * 3 + 20)) 0 inactive
    echo '</svg>'
} > "$OUT/decoration.svg"

# ---- buttons --------------------------------------------------------------------
GLYPH_A="#13202d"; GLYPH_I="#77808a"
HOVER_BG="#ffffff"; HOVER_OP=0.50
PRESS_BG="#0b2f55"; PRESS_OP=0.26
CLOSE_BG="#c4433a"; CLOSE_HOVER="#e0574c"; CLOSE_PRESS="#9b2d27"

shape() { # x y w h fill opacity -- flat, square top, 3px rounded lower corners
    local x=$1 y=$2 w=$3 h=$4 r=3
    printf '    <path d="M%s,%s H%s V%s Q%s,%s %s,%s H%s Q%s,%s %s,%s Z" fill="%s"%s/>\n' \
        "$x" "$y" $((x+w)) $((y+h-r)) $((x+w)) $((y+h)) $((x+w-r)) $((y+h)) $((x+r)) "$x" $((y+h)) "$x" $((y+h-r)) \
        "$5" "${6:+ fill-opacity=\"$6\"}"
}

glyph() { # kind x y w colour opacity
    local kind=$1 x=$2 y=$3 w=$4 c=$5 op=${6:-1}
    local cx=$((x + w / 2))
    printf '    <g fill="%s" fill-opacity="%s" stroke="%s" stroke-opacity="%s">\n' "$c" "$op" "$c" "$op"
    case $kind in
        minimize)
            printf '      <rect x="%s" y="%s" width="10" height="2" stroke="none"/>\n' $((cx-5)) $((y+12)) ;;
        maximize)
            printf '      <rect x="%s" y="%s" width="10" height="2" stroke="none"/>\n' $((cx-5)) $((y+5))
            printf '      <rect x="%s" y="%s" width="1" height="8" stroke="none"/>\n' $((cx-5)) $((y+5))
            printf '      <rect x="%s" y="%s" width="1" height="8" stroke="none"/>\n' $((cx+4)) $((y+5))
            printf '      <rect x="%s" y="%s" width="10" height="1" stroke="none"/>\n' $((cx-5)) $((y+12)) ;;
        restore)
            # back window
            printf '      <rect x="%s" y="%s" width="8" height="2" stroke="none"/>\n' $((cx-3)) $((y+4))
            printf '      <rect x="%s" y="%s" width="1" height="7" stroke="none"/>\n' $((cx+4)) $((y+4))
            printf '      <rect x="%s" y="%s" width="1" height="3" stroke="none"/>\n' $((cx-3)) $((y+4))
            printf '      <rect x="%s" y="%s" width="2" height="1" stroke="none"/>\n' $((cx+3)) $((y+10))
            # front window
            printf '      <rect x="%s" y="%s" width="8" height="2" stroke="none"/>\n' $((cx-5)) $((y+7))
            printf '      <rect x="%s" y="%s" width="1" height="7" stroke="none"/>\n' $((cx-5)) $((y+7))
            printf '      <rect x="%s" y="%s" width="1" height="7" stroke="none"/>\n' $((cx+2)) $((y+7))
            printf '      <rect x="%s" y="%s" width="8" height="1" stroke="none"/>\n' $((cx-5)) $((y+13)) ;;
        close)
            printf '      <path d="M%s,%s L%s,%s M%s,%s L%s,%s" fill="none" stroke-width="1.6"/>\n' \
                "$((cx-4)).5" $((y+5)) "$((cx+4)).5" $((y+14)) "$((cx+4)).5" $((y+5)) "$((cx-4)).5" $((y+14)) ;;
    esac
    printf '    </g>\n'
}

button_file() { # kind width
    local kind=$1 w=$2 n=0
    local states=(active hover pressed inactive hover-inactive pressed-inactive deactivated deactivated-inactive)
    {
        echo '<?xml version="1.0" encoding="UTF-8"?>'
        echo '<!-- WindBlows title bar button. Generated by tools/make-aurorae.sh. -->'
        printf '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">\n' \
            $(((w + 4) * ${#states[@]})) $BTN_H $(((w + 4) * ${#states[@]})) $BTN_H
        for st in "${states[@]}"; do
            local x=$((n * (w + 4))) y=0
            open_el "$st-center"; bounds $x $y $w $BTN_H
            if [[ $kind == close ]]; then
                case $st in
                    active)               shape $x $y $w $BTN_H "$CLOSE_BG";    glyph close $x $y $w "#ffffff" ;;
                    hover|hover-inactive) shape $x $y $w $BTN_H "$CLOSE_HOVER"; glyph close $x $y $w "#ffffff" ;;
                    pressed|pressed-inactive) shape $x $y $w $BTN_H "$CLOSE_PRESS"; glyph close $x $y $w "#ffffff" ;;
                    inactive)             glyph close $x $y $w "$GLYPH_I" ;;
                    deactivated)          shape $x $y $w $BTN_H "$CLOSE_BG" 0.45; glyph close $x $y $w "#ffffff" 0.6 ;;
                    deactivated-inactive) glyph close $x $y $w "$GLYPH_I" 0.4 ;;
                esac
            else
                case $st in
                    active)               glyph "$kind" $x $y $w "$GLYPH_A" ;;
                    hover|hover-inactive) shape $x $y $w $BTN_H "$HOVER_BG" $HOVER_OP; glyph "$kind" $x $y $w "$GLYPH_A" ;;
                    pressed|pressed-inactive) shape $x $y $w $BTN_H "$PRESS_BG" $PRESS_OP; glyph "$kind" $x $y $w "$GLYPH_A" ;;
                    inactive)             glyph "$kind" $x $y $w "$GLYPH_I" ;;
                    deactivated)          glyph "$kind" $x $y $w "$GLYPH_A" 0.35 ;;
                    deactivated-inactive) glyph "$kind" $x $y $w "$GLYPH_I" 0.35 ;;
                esac
            fi
            close_el
            n=$((n + 1))
        done
        echo '</svg>'
    } > "$OUT/$kind.svg"
}
button_file minimize $BTN_W
button_file maximize $BTN_W
button_file restore $BTN_W
button_file close $CLOSE_W

cat > "$OUT/WindBlowsrc" <<EOF
# WindBlows window decoration. Generated by tools/make-aurorae.sh.
[General]
ActiveTextColor=16,26,38,255
InactiveTextColor=104,112,122,255
UseTextShadow=false
HaloActive=false
HaloInactive=false
TitleAlignment=Center
TitleVerticalAlignment=Center
Animation=120
Shadow=true

[Layout]
BorderLeft=$BL
BorderRight=$BR
BorderBottom=$BB
TitleEdgeTop=$TET
TitleEdgeBottom=$TEB
TitleEdgeLeft=8
TitleEdgeRight=6
TitleEdgeTopMaximized=0
TitleEdgeBottomMaximized=2
TitleEdgeLeftMaximized=4
TitleEdgeRightMaximized=0
TitleBorderLeft=6
TitleBorderRight=6
TitleHeight=$TH
ButtonWidth=$BTN_W
ButtonWidthMinimize=$BTN_W
ButtonWidthMaximizeRestore=$BTN_W
ButtonWidthClose=$CLOSE_W
ButtonWidthMenu=16
ButtonHeight=$BTN_H
ButtonSpacing=0
ButtonMarginTop=0
ButtonMarginTopMaximized=0
ExplicitButtonSpacer=8
PaddingTop=$PT
PaddingBottom=$PB
PaddingLeft=$PL
PaddingRight=$PR
EOF

cat > "$OUT/metadata.desktop" <<'EOF'
[Desktop Entry]
Name=WindBlows
Comment=Windows 7 glass meets Windows 8.1 flat
X-KDE-PluginInfo-Author=WindBlows
X-KDE-PluginInfo-Name=WindBlows
X-KDE-PluginInfo-Version=1.0
X-KDE-PluginInfo-License=GPL-2.0-or-later
EOF

echo "Wrote $OUT"
ls -l "$OUT"
