# Appendice B del brief UI (Incremetropolis_UI_brief_ComfyUI.md), copiata senza modifiche.
import math
K="#2B3440"
S=f'stroke="{K}" stroke-width="3" stroke-linejoin="round" stroke-linecap="round"'
def svg(w,h,inner,label=None):
    a=f'role="img" aria-label="{label}"' if label else 'aria-hidden="true"'
    return f'<svg width="{w}" height="{h}" viewBox="0 0 {w} {h}" {a}>{inner}</svg>'
# 1 pacchi
def package(c="#E0A866",tape="#C98A4B",w=64,h=56):
    return svg(w+6,h+6,f'<g {S} transform="translate(3 3)"><rect width="{w}" height="{h}" rx="6" fill="{c}"/><path d="M{w/2} 0v{h}M0 {h*0.38}h{w}" fill="none" stroke="{tape}" stroke-width="6"/><rect width="{w}" height="{h}" rx="6" fill="none"/></g>')
# 2 ruota
WCOL=["#F0726A","#FFFFFF","#5B9BD5","#FFFFFF","#57C17F","#FFFFFF","#F5B82E","#FFFFFF"]
WCOL=["#F0726A","#FFE08A","#5B9BD5","#FFD1DA","#57C17F","#CFE0F2","#F5B82E","#E3D6FA"]
def wheel(r=200,labels=True):
    cx=cy=r+8; s=""
    for i in range(8):
        a0=math.radians(-90-22.5+i*45); a1=math.radians(-90+22.5+i*45)
        x0,y0=cx+r*math.cos(a0),cy+r*math.sin(a0); x1,y1=cx+r*math.cos(a1),cy+r*math.sin(a1)
        s+=f'<path d="M{cx} {cy}L{x0:.1f} {y0:.1f}A{r} {r} 0 0 1 {x1:.1f} {y1:.1f}z" fill="{WCOL[i]}" {S}/>'
        if labels:
            am=math.radians(-90+i*45); tx,ty=cx+r*0.66*math.cos(am),cy+r*0.66*math.sin(am)
            s+=f'<text x="{tx:.0f}" y="{ty:.0f}" text-anchor="middle" dominant-baseline="middle" font-family="Nunito, sans-serif" font-weight="800" font-size="{max(15,int(r*0.09))}" fill="{K}" transform="rotate({i*45} {tx:.0f} {ty:.0f})">[premio]</text>'
    s+=f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="none" stroke="{K}" stroke-width="6"/>'
    for i in range(16):
        a=math.radians(i*22.5); s+=f'<circle cx="{cx+(r-0)*math.cos(a):.1f}" cy="{cy+(r-0)*math.sin(a):.1f}" r="{max(3,r*0.025):.1f}" fill="#FFF8EC" stroke="{K}" stroke-width="2"/>'
    s+=f'<circle cx="{cx}" cy="{cy}" r="{r*0.12:.0f}" fill="#FFF8EC" {S}/>'
    return svg(2*r+16,2*r+16,s,"Ruota con 8 spicchi")
def pointer(w=56):
    h=w*1.2
    return svg(w+6,h+6,f'<path d="M3 3h{w}l-{w/2} {h}z" fill="{K}" stroke="#FFF8EC" stroke-width="3" stroke-linejoin="round"/>',"Puntatore")
# 3 incrocio
def car_top(c,horizontal=True):
    if horizontal:
        return svg(70,40,f'<g {S}><rect x="3" y="3" width="64" height="34" rx="10" fill="{c}"/><rect x="38" y="8" width="16" height="24" rx="4" fill="#DCEFF7"/><rect x="12" y="9" width="10" height="22" rx="3" fill="#DCEFF7"/></g>')
    return svg(40,70,f'<g {S}><rect x="3" y="3" width="34" height="64" rx="10" fill="{c}"/><rect x="8" y="38" width="24" height="16" rx="4" fill="#DCEFF7"/><rect x="9" y="12" width="22" height="10" rx="3" fill="#DCEFF7"/></g>')
def crossroads(n=300):
    r=n*0.36; a=(n-r)/2; b=a+r
    s=f'<rect width="{n}" height="{n}" fill="#9ED08A"/><rect x="{a}" y="0" width="{r}" height="{n}" fill="#A3ACB8"/><rect x="0" y="{a}" width="{n}" height="{r}" fill="#A3ACB8"/>'
    s+=f'<path d="M{n/2} 0V{a-14}M{n/2} {b+14}V{n}M0 {n/2}H{a-14}M{b+14} {n/2}H{n}" stroke="#F4F1E8" stroke-width="4" stroke-dasharray="14 12"/>'
    for i in range(5):
        d=a+8+i*(r-16)/4.5
        s+=f'<rect x="{d:.0f}" y="{a-12}" width="9" height="10" fill="#F4F1E8"/><rect x="{d:.0f}" y="{b+2}" width="9" height="10" fill="#F4F1E8"/><rect x="{a-12}" y="{d:.0f}" width="10" height="9" fill="#F4F1E8"/><rect x="{b+2}" y="{d:.0f}" width="10" height="9" fill="#F4F1E8"/>'
    s+=f'<rect x="1.5" y="1.5" width="{n-3}" height="{n-3}" fill="none" stroke="{K}" stroke-width="3" rx="6"/>'
    return svg(n,n,s,"Incrocio visto dall'alto")
def tlight(state="red"):
    on={"red":("#F0726A","#5B6573","#5B6573"),"yellow":("#5B6573","#F2B233","#5B6573"),"green":("#5B6573","#5B6573","#57C17F")}[state]
    return svg(46,112,f'<g {S}><rect x="3" y="3" width="40" height="92" rx="12" fill="#3A4452"/><circle cx="23" cy="24" r="10" fill="{on[0]}"/><circle cx="23" cy="49" r="10" fill="{on[1]}"/><circle cx="23" cy="74" r="10" fill="{on[2]}"/><path d="M23 95v14" fill="none"/></g>',f"Semaforo {state}")
# 4 tubi
def pipe(kind,water=False,n=88):
    c="#5BB6E0" if water else "#C3CBD5"; m=n/2; t=n*0.30
    bg=f'<rect x="1.5" y="1.5" width="{n-3}" height="{n-3}" rx="12" fill="#FFF8EC" stroke="#E3D3B8" stroke-width="3"/>'
    segs={"straight":["N","S"],"bend":["N","E"],"t":["W","E","S"],"cross":["N","S","E","W"]}[kind]
    rect={"N":(m-t/2,0,t,m+t/2),"S":(m-t/2,m-t/2,t,m+t/2),"E":(m-t/2,m-t/2,m+t/2,t),"W":(0,m-t/2,m+t/2,t)}
    s=bg
    for d in segs:
        x,y,w,h=rect[d]; s+=f'<rect x="{x:.1f}" y="{y:.1f}" width="{w:.1f}" height="{h:.1f}" fill="{c}"/>'
    # outline via stroke pass
    for d in segs:
        x,y,w,h=rect[d]
        if d in "NS": s+=f'<path d="M{x:.1f} {y:.1f}v{h:.1f}M{x+w:.1f} {y:.1f}v{h:.1f}" stroke="{K}" stroke-width="3"/>'
        else: s+=f'<path d="M{x:.1f} {y:.1f}h{w:.1f}M{x:.1f} {y+h:.1f}h{w:.1f}" stroke="{K}" stroke-width="3"/>'
    s+=f'<rect x="{m-t/2-4:.1f}" y="{m-t/2-4:.1f}" width="{t+8:.1f}" height="{t+8:.1f}" rx="6" fill="{c}" stroke="{K}" stroke-width="3"/>'
    return svg(n,n,s)
def source(n=88):
    return svg(n,n,f'<rect x="1.5" y="1.5" width="{n-3}" height="{n-3}" rx="12" fill="#DCEFF7" stroke="#E3D3B8" stroke-width="3"/><g {S}><rect x="18" y="22" width="52" height="44" rx="10" fill="#5BB6E0"/><path d="M44 30c8 9 8 15 0 18-8-3-8-9 0-18z" fill="#FFFFFF"/></g>',"Sorgente d'acqua")
def house_tile(n=88,lit=None):
    win="#FFE14D" if lit else ("#5B6573" if lit is False else "#8FD0E8")
    return svg(n,n,f'<rect x="1.5" y="1.5" width="{n-3}" height="{n-3}" rx="12" fill="#FFF8EC" stroke="#E3D3B8" stroke-width="3"/><g {S}><rect x="22" y="38" width="44" height="34" fill="#FFF1D6"/><path d="M16 40 44 16l28 24z" fill="#F0726A"/><rect x="30" y="46" width="10" height="10" fill="{win}"/><rect x="48" y="46" width="10" height="10" fill="{win}"/></g>',"Casa")
# 5 blackout
def house_front(lit=True,n=96):
    win="#FFE14D" if lit else "#4A5563"; wall="#FFF1D6" if lit else "#C9CDD3"; roof="#F0726A" if lit else "#8E959E"
    glow=f'<circle cx="{n/2}" cy="{n*0.6}" r="{n*0.46}" fill="#FFE98A" opacity="0.5"/>' if lit else ""
    return svg(n,n,f'{glow}<g {S}><rect x="18" y="42" width="60" height="44" fill="{wall}"/><path d="M10 46 48 14l38 32z" fill="{roof}"/><rect x="27" y="52" width="14" height="14" fill="{win}"/><rect x="55" y="52" width="14" height="14" fill="{win}"/><rect x="41" y="68" width="14" height="18" fill="#C98A4B"/></g>',"Casa illuminata" if lit else "Casa al buio")
def cable(sec="0:05"):
    return svg(200,110,f'<g {S}><path d="M6 70c20-6 40-6 60 2" fill="none" stroke-width="6"/><path d="M134 72c20-8 40-8 60-2" fill="none" stroke-width="6"/><path d="M66 72l10-6M134 72l-10 4" fill="none" stroke-width="6"/><path d="M92 56l8 14 8-12 4 16" fill="none" stroke="#F2B233" stroke-width="4"/><rect x="66" y="8" width="68" height="36" rx="18" fill="#FFFFFF"/><path d="M100 44v8" fill="none"/></g><text x="100" y="33" text-anchor="middle" font-family="Fredoka, sans-serif" font-weight="600" font-size="20" fill="{K}">{sec}</text>',"Cavo rotto con conto alla rovescia")
# 6 merci
def good(kind,n=84):
    bg=f'<rect x="1.5" y="1.5" width="{n-3}" height="{n-3}" rx="16" fill="#FFFFFF" stroke="#E3D3B8" stroke-width="3"/>'
    g={"apples":f'<g {S}><path d="M42 22q2-8 8-10" fill="none"/><path d="M42 24c-10-6-24 2-20 18 3 12 12 18 20 14 8 4 17-2 20-14 4-16-10-24-20-18z" fill="#F0726A"/><path d="M44 18c6-6 12-4 14 0-6 4-10 3-14 0z" fill="#57C17F"/></g>',
       "bread":f'<g {S}><path d="M16 52c-4-18 10-26 26-26s30 8 26 26c-1 6-6 8-12 8H28c-6 0-11-2-12-8z" fill="#E0A866"/><path d="M30 34l-4 10M42 32l-3 12M54 34l-3 10" fill="none" stroke="#B57A3C"/></g>',
       "cheese":f'<g {S}><path d="M14 56V38l50-16 6 10v24z" fill="#F5D04A"/><path d="M14 38l56-6" fill="none"/><circle cx="30" cy="46" r="4" fill="#E0B030"/><circle cx="52" cy="48" r="5" fill="#E0B030"/><circle cx="44" cy="40" r="2.5" fill="#E0B030"/></g>',
       "fish":f'<g {S}><path d="M14 42c10-14 34-16 46 0-12 16-36 14-46 0z" fill="#7FB0E0"/><path d="M60 42l12-10v20z" fill="#5B9BD5"/><circle cx="26" cy="39" r="2.5" fill="{K}"/><path d="M36 34q4 8 0 16" fill="none" stroke-width="2"/></g>',
       "flowers":f'<g {S}><path d="M42 44v26M42 58c-6-6-12-4-14 0 6 4 10 4 14 0z" fill="#57C17F"/><circle cx="42" cy="22" r="7" fill="#FF9CB0"/><circle cx="31" cy="31" r="7" fill="#FF9CB0"/><circle cx="53" cy="31" r="7" fill="#FF9CB0"/><circle cx="35" cy="42" r="7" fill="#FF9CB0"/><circle cx="49" cy="42" r="7" fill="#FF9CB0"/><circle cx="42" cy="33" r="6" fill="#F5D04A"/></g>'}[kind]
    return svg(n,n,bg+g,kind)
# 7 piano quartiere
PC=["#A98BF0","#5B9BD5","#57C17F","#F5B82E","#F0726A"]
def shape(cells,col,u=36):
    w=max(c[0] for c in cells)+1; h=max(c[1] for c in cells)+1
    s="".join(f'<rect x="{3+x*u}" y="{3+y*u}" width="{u}" height="{u}" rx="6" fill="{col}" {S}/>' for x,y in cells)
    return svg(w*u+6,h*u+6,s)
SHAPES=[([(0,0),(1,0),(2,0),(3,0)],PC[1]),([(0,0),(0,1),(0,2),(1,2)],PC[0]),([(0,0),(1,0),(2,0),(1,1)],PC[2]),([(0,0),(1,0),(0,1),(1,1)],PC[3]),([(1,0),(2,0),(0,1),(1,1)],PC[4])]
def grid6(u=56,fill=None):
    s=f'<rect x="1.5" y="1.5" width="{6*u+3}" height="{6*u+3}" rx="12" fill="#FFF8EC" stroke="{K}" stroke-width="3"/>'
    for i in range(6):
        for j in range(6):
            col="#F6EAD3"
            if fill and (i,j) in fill: col=fill[(i,j)]
            s+=f'<rect x="{3+i*u+3}" y="{3+j*u+3}" width="{u-6}" height="{u-6}" rx="6" fill="{col}" stroke="#E3D3B8" stroke-width="2"/>'
    return svg(6*u+6,6*u+6,s,"Griglia 6 per 6")
ROT=f'<svg width="40" height="40" viewBox="0 0 48 48" aria-hidden="true"><g {S} fill="none" stroke-width="4"><path d="M38 24a14 14 0 1 1-5-10.7"/><path d="M34 6v8h-8"/></g></svg>'
# 8 lotteria
def sym(kind,n=72):
    g={"coin":f'<g {S}><circle cx="36" cy="36" r="20" fill="#F5B82E"/><circle cx="36" cy="36" r="11" fill="none" stroke="#B7791C"/></g>',
       "house":f'<g {S}><rect x="22" y="34" width="28" height="22" fill="#FFF1D6"/><path d="M16 36 36 18l20 18z" fill="#F0726A"/><rect x="32" y="44" width="8" height="12" fill="#C98A4B"/></g>',
       "star":f'<g {S}><path d="M36 14l6.5 13.5 14.5 2-10.5 10 2.5 14.5L36 47l-13 7 2.5-14.5-10.5-10 14.5-2z" fill="#F5D04A"/></g>',
       "crown":f'<g {S}><path d="M18 48l-3-22 11 9 10-15 10 15 11-9-3 22z" fill="#A98BF0"/><rect x="18" y="48" width="36" height="8" rx="2" fill="#7A5BD6"/></g>'}[kind]
    return svg(n,n,f'<rect x="1.5" y="1.5" width="{n-3}" height="{n-3}" rx="14" fill="#FFFFFF" stroke="#E3D3B8" stroke-width="3"/>'+g,kind)
def cover(n=72):
    dots="".join(f'<circle cx="{12+(i%5)*12}" cy="{12+(i//5)*12}" r="2" fill="#9AA5B2"/>' for i in range(25))
    return svg(n,n,f'<rect x="1.5" y="1.5" width="{n-3}" height="{n-3}" rx="14" fill="#C3CBD5" stroke="{K}" stroke-width="3"/>{dots}<text x="{n/2}" y="{n/2+7}" text-anchor="middle" font-family="Fredoka, sans-serif" font-weight="600" font-size="22" fill="{K}">?</text>',"Copertura da grattare")
def card3(cells,n=72,g=8):
    w=3*n+2*g+32
    inner=""
    for i,c in enumerate(cells):
        x=16+(i%3)*(n+g); y=16+(i//3)*(n+g)
        inner+=f'<g transform="translate({x} {y})">{c}</g>'
    return svg(w,w,f'<rect x="1.5" y="1.5" width="{w-3}" height="{w-3}" rx="20" fill="#7A5BD6" stroke="{K}" stroke-width="3"/>{inner}',"Cartella 3 per 3")
# 9 drone
def photo(diff=False,w=320,h=220):
    s=f'<rect width="{w}" height="{h}" fill="#9ED08A"/><rect x="0" y="96" width="{w}" height="30" fill="#A3ACB8"/><rect x="150" y="0" width="30" height="{h}" fill="#A3ACB8"/>'
    blocks=[(16,14,54,40,"#F0726A"),(82,20,44,34,"#5B9BD5"),(196,12,50,44,"#57C17F"),(258,22,44,30,"#F0726A"),(20,142,48,40,"#F5B82E"),(84,150,44,44,"#5B9BD5"),(200,140,60,36,"#A98BF0"),(270,150,34,40,"#F5B82E")]
    for i,(x,y,bw,bh,c) in enumerate(blocks):
        if diff and i==6: c="#F0726A"
        s+=f'<rect x="{x}" y="{y}" width="{bw}" height="{bh}" rx="4" fill="{c}" stroke="{K}" stroke-width="2"/><rect x="{x+6}" y="{y+6}" width="{bw-12}" height="{bh-12}" rx="2" fill="#FFFFFF" opacity="0.35"/>'
    for tx,ty in [(136,60),(300,82),(70,200),(186,196)] if not diff else [(136,60),(300,82),(186,196)]:
        s+=f'<circle cx="{tx}" cy="{ty}" r="9" fill="#5DB863" stroke="{K}" stroke-width="2"/>'
    s+=f'<rect x="1.5" y="1.5" width="{w-3}" height="{h-3}" rx="8" fill="none" stroke="{K}" stroke-width="3"/>'
    return s
def photo_svg(diff=False,marker=False,w=320,h=220):
    m=""
    if marker: m=f'<circle cx="230" cy="158" r="34" fill="none" stroke="#FFF8EC" stroke-width="9"/><circle cx="230" cy="158" r="34" fill="none" stroke="{K}" stroke-width="4"/><circle cx="230" cy="158" r="34" fill="none" stroke="#FFD84D" stroke-width="3" stroke-dasharray="1 0"/>'
    return svg(w,h,photo(diff,w,h)+m,"Foto dall'alto del quartiere")
def marker_found():
    return svg(84,84,f'<circle cx="42" cy="42" r="34" fill="none" stroke="#FFF8EC" stroke-width="10"/><circle cx="42" cy="42" r="34" fill="none" stroke="#FFD84D" stroke-width="5"/><circle cx="42" cy="42" r="38.5" fill="none" stroke="{K}" stroke-width="2"/><circle cx="42" cy="42" r="29.5" fill="none" stroke="{K}" stroke-width="2"/>',"Segno di differenza trovata")
# 10 bici
def bikemap(w=420,h=280):
    s=f'<rect width="{w}" height="{h}" fill="#9ED08A"/>'
    for x in (60,210,360): s+=f'<rect x="{x-14}" y="0" width="28" height="{h}" fill="#A3ACB8"/>'
    for y in (60,200): s+=f'<rect x="0" y="{y-14}" width="{w}" height="28" fill="#A3ACB8"/>'
    for x in (60,210,360): s+=f'<path d="M{x} 0V{h}" stroke="#F4F1E8" stroke-width="2" stroke-dasharray="8 8"/>'
    for y in (60,200): s+=f'<path d="M0 {y}H{w}" stroke="#F4F1E8" stroke-width="2" stroke-dasharray="8 8"/>'
    for bx,by in [(90,82),(150,90),(240,84),(300,96),(96,220),(250,222)]:
        s+=f'<rect x="{bx}" y="{by}" width="40" height="40" rx="4" fill="#FFF1D6" stroke="{K}" stroke-width="2"/>'
    s+=f'<rect x="1.5" y="1.5" width="{w-3}" height="{h-3}" rx="10" fill="none" stroke="{K}" stroke-width="3"/>'
    return svg(w,h,s,"Mappa stradale dall'alto")
def bike_top():
    return svg(36,72,f'<g {S}><rect x="15" y="3" width="6" height="18" rx="3" fill="{K}"/><rect x="15" y="51" width="6" height="18" rx="3" fill="{K}"/><path d="M6 16h24" fill="none"/><rect x="11" y="24" width="14" height="26" rx="7" fill="#5B9BD5"/><circle cx="18" cy="30" r="7" fill="#F6D3AE"/><rect x="10" y="48" width="16" height="12" rx="2" fill="#E0A866"/></g>',"Bici vista dall'alto")
def pkg_marker():
    return svg(56,70,f'<g {S}><path d="M28 66C16 50 6 40 6 28a22 22 0 0 1 44 0c0 12-10 22-22 38z" fill="#FF9A52"/><rect x="17" y="17" width="22" height="20" rx="3" fill="#FFF1D6"/><path d="M28 17v20" fill="none" stroke-width="2"/></g>',"Segnaposto pacco")
def delivery_house():
    return svg(64,64,f'<g {S}><rect x="6" y="6" width="52" height="52" rx="6" fill="#F0726A"/><path d="M6 32h52M32 6v52" fill="none" stroke="#D65A52" stroke-width="2"/><circle cx="50" cy="14" r="9" fill="#57C17F"/><path d="M46 14l3 3 5-6" fill="none" stroke="#FFFFFF" stroke-width="2.5"/></g>',"Casa di consegna vista dall'alto")

