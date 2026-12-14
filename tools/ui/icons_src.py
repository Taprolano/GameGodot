# Appendice A del brief UI (Incremetropolis_UI_brief_ComfyUI.md), copiata senza modifiche. Eccezione: "sawmill" ora disegna la fabbrica (13 dic, richiesta di Mauro).
S='stroke="#2B3440" stroke-width="3" stroke-linejoin="round" stroke-linecap="round"'
I={
# risorse
"coins":f'<g {S}><circle cx="29" cy="19" r="12" fill="#D9962A"/><circle cx="20" cy="28" r="13" fill="#F5B82E"/><circle cx="20" cy="28" r="6.5" fill="none" stroke="#B7791C"/></g>',
"materials":f'<g {S}><rect x="6" y="27" width="36" height="11" rx="3" fill="#C98A4B"/><rect x="10" y="14" width="30" height="11" rx="3" fill="#E0A866"/><path d="M14 32h6M28 32h8M16 19.5h8" fill="none"/></g>',
"residents":f'<g {S}><circle cx="31" cy="16" r="7" fill="#F2C9A0"/><path d="M21 40a10 10 0 0 1 20 0z" fill="#7FB0E0"/><circle cx="18" cy="19" r="8" fill="#F6D3AE"/><path d="M6 42a12 12 0 0 1 24 0z" fill="#5B9BD5"/></g>',
"energy":f'<g {S}><path d="M27 4 10 27h12l-3 17 19-25H26z" fill="#FFD23F"/></g>',
"happiness":f'<g {S}><circle cx="24" cy="24" r="17" fill="#FF9CB0"/><path d="M17 27q7 7 14 0" fill="none"/><circle cx="18" cy="20" r="1.5" fill="#2B3440"/><circle cx="30" cy="20" r="1.5" fill="#2B3440"/></g>',
"prestige":f'<g {S}><path d="M8 33 6 13l10 9 8-13 8 13 10-9-2 20z" fill="#A98BF0"/><rect x="8" y="33" width="32" height="8" rx="2" fill="#7A5BD6"/></g>',
"specpoints":f'<g {S}><path d="M24 5 40 14v20L24 43 8 34V14z" fill="#4CC3B5"/><path d="M24 18v7l-7 5M24 25l7 5" fill="none"/><circle cx="24" cy="17" r="4" fill="#FFFFFF"/><circle cx="17" cy="30" r="4" fill="#FFFFFF"/><circle cx="31" cy="30" r="4" fill="#FFFFFF"/></g>',
"tokens":f'<g {S}><path d="M6 16a3 3 0 0 1 3-3h30a3 3 0 0 1 3 3v4a4 4 0 0 0 0 8v4a3 3 0 0 1-3 3H9a3 3 0 0 1-3-3v-4a4 4 0 0 0 0-8z" fill="#FF9A52"/><path d="M30 16v16" fill="none" stroke-dasharray="2 5"/></g>',
# interfaccia
"objectives":f'<g {S}><rect x="10" y="8" width="28" height="34" rx="4" fill="#FFF8EC"/><rect x="17" y="5" width="14" height="7" rx="2" fill="#7FB0E0"/><path d="m16 24 4 4 8-9M16 35h16" fill="none"/></g>',
"achievements":f'<g {S}><path d="M15 11H8v3a7 7 0 0 0 7 7M33 11h7v3a7 7 0 0 1-7 7M24 28v6" fill="none"/><path d="M15 7h18v12a9 9 0 0 1-18 0z" fill="#F5B82E"/><rect x="15" y="34" width="18" height="7" rx="2" fill="#C98A4B"/></g>',
"menu":'<g stroke="#2B3440" stroke-linecap="round" fill="none" stroke-width="4"><path d="M11 14h26M11 24h26M11 34h26"/></g>',
"close":'<g stroke="#2B3440" stroke-linecap="round" fill="none" stroke-width="4.5"><path d="m14 14 20 20M34 14 14 34"/></g>',
"settings":'<g><circle cx="24" cy="24" r="15" fill="none" stroke="#2B3440" stroke-width="7" stroke-dasharray="5.89 5.89"/><circle cx="24" cy="24" r="12" fill="#B9C3CF" stroke="#2B3440" stroke-width="3"/><circle cx="24" cy="24" r="4.5" fill="#FFF8EC" stroke="#2B3440" stroke-width="3"/></g>',
"language":f'<g {S}><circle cx="24" cy="24" r="17" fill="#8FD0E8"/><path d="M7 24h34M24 7c-7 5-7 29 0 34M24 7c7 5 7 29 0 34" fill="none"/></g>',
"lock":f'<g {S}><path d="M16 22v-6a8 8 0 0 1 16 0v6" fill="none"/><rect x="11" y="22" width="26" height="20" rx="4" fill="#B9C3CF"/><path d="M24 30v5" fill="none"/></g>',
"check":f'<g {S}><circle cx="24" cy="24" r="17" fill="#57C17F"/><path d="m16 24 6 6 11-12" fill="none" stroke="#FFFFFF" stroke-width="4"/></g>',
"clock":f'<g {S}><circle cx="24" cy="25" r="16" fill="#FFF8EC"/><path d="M24 16v9l6 4" fill="none"/></g>',
"warning":f'<g {S}><path d="M24 5 44 40H4z" fill="#F2B233"/><path d="M24 17v11" fill="none" stroke-width="4"/><circle cx="24" cy="34" r="2" fill="#2B3440" stroke="none"/></g>',
# strumenti
"select":f'<g {S}><path d="M13 6v30l8-7 5 12 6-3-5-11h11z" fill="#FFFFFF"/></g>',
"bulldozer":f'<g {S}><rect x="14" y="13" width="16" height="13" rx="2" fill="#F2B233"/><rect x="18" y="16" width="8" height="6" rx="1" fill="#8FD0E8"/><rect x="8" y="26" width="28" height="8" rx="2" fill="#F2B233"/><path d="M36 22h4l2 16h-6z" fill="#B9C3CF"/><rect x="7" y="34" width="28" height="8" rx="4" fill="#5B6573"/></g>',
"move":f'<g {S} fill="none"><path d="M24 7v34M7 24h34M18 13l6-6 6 6M18 35l6 6 6-6M13 18l-6 6 6 6M35 18l6 6-6 6"/></g>',
"upgrade":f'<g {S}><circle cx="24" cy="24" r="17" fill="#57C17F"/><path d="M24 33V16M16 24l8-8 8 8" fill="none" stroke="#FFFFFF" stroke-width="4"/></g>',
"view":f'<g {S}><path d="M4 24s7-12 20-12 20 12 20 12-7 12-20 12S4 24 4 24z" fill="#FFFFFF"/><circle cx="24" cy="24" r="7" fill="#5B9BD5"/></g>',
# viste
"view_normal":f'<g {S}><rect x="5" y="5" width="38" height="38" rx="9" fill="#BFE3B0"/><path d="M14 35V23l10-8 10 8v12z" fill="#FFF8EC"/></g>',
"view_happiness":f'<g {S}><rect x="5" y="5" width="38" height="38" rx="9" fill="#FFD1DA"/><circle cx="24" cy="24" r="11" fill="#FF9CB0"/><path d="M19 26q5 5 10 0" fill="none"/></g>',
"view_energy":f'<g {S}><rect x="5" y="5" width="38" height="38" rx="9" fill="#FFF0A8"/><path d="M26 11 15 26h8l-2 11 12-16h-8z" fill="#FFD23F"/></g>',
"view_connections":f'<g {S}><rect x="5" y="5" width="38" height="38" rx="9" fill="#CFE0F2"/><path d="M15 15l18 9-18 9" fill="none"/><circle cx="15" cy="15" r="4" fill="#5B9BD5"/><circle cx="33" cy="24" r="4" fill="#5B9BD5"/><circle cx="15" cy="33" r="4" fill="#5B9BD5"/></g>',
# edifici
"road":f'<g {S}><rect x="6" y="6" width="36" height="36" rx="6" fill="#A3ACB8"/><path d="M24 10v5M24 21.5v5M24 33v5" fill="none" stroke="#FFFFFF"/></g>',
"house":f'<g {S}><rect x="12" y="20" width="24" height="20" fill="#FFF1D6"/><path d="M7 22 24 8l17 14z" fill="#F0726A"/><rect x="20" y="29" width="8" height="11" fill="#C98A4B"/></g>',
"shop":f'<g {S}><rect x="9" y="20" width="30" height="20" fill="#FFF1D6"/><path d="M7 11h34l-2 10H9z" fill="#5B9BD5"/><path d="M15 11l-1 10M24 11v10M33 11l1 10" fill="none" stroke-width="2"/><rect x="14" y="27" width="9" height="13" fill="#8FD0E8"/><rect x="27" y="27" width="8" height="7" fill="#8FD0E8"/></g>',
"sawmill":f'<g {S}><rect x="32" y="6" width="7" height="16" fill="#B9C3CF"/><path d="M6 42 V22 L16 14 V22 L26 14 V22 L36 14 V42 Z" fill="#E0A866"/><rect x="11" y="30" width="6" height="6" fill="#7FC8F0"/><rect x="23" y="30" width="6" height="6" fill="#7FC8F0"/><rect x="36" y="24" width="6" height="18" fill="#C98A4B"/></g>',
"powerplant":f'<g {S}><path d="M15 10c0-3 3-3 3-6M21 10c0-3 3-3 3-6" fill="none"/><path d="M10 40c3-8 3-18 0-26h16c-3 8-3 18 0 26z" fill="#DDE3EA"/><rect x="26" y="24" width="14" height="16" fill="#B9C3CF"/><path d="M34 27l-3 5h4l-2 5" fill="none" stroke-width="2"/><path d="M6 40h36" fill="none"/></g>',
"park":f'<g {S}><path d="M24 30v10M36 36v4M6 40h36" fill="none"/><circle cx="22" cy="18" r="12" fill="#6CC46F"/><circle cx="36" cy="30" r="6" fill="#8AD38A"/></g>',
"solarfarm":f'<g {S}><circle cx="37" cy="11" r="5" fill="#FFD23F"/><path d="M5 38l6-14h16l-6 14zM22 38l6-14h15l-6 14z" fill="#3F6FB5"/><path d="M8 31h16M25 31h15" fill="none" stroke="#8FD0E8" stroke-width="2"/></g>',
"watertower":f'<g {S}><path d="M15 26l-4 16M33 26l4 16M17 34h14" fill="none"/><rect x="10" y="9" width="28" height="17" rx="8" fill="#7FB0E0"/><path d="M15 17h18" fill="none" stroke="#FFFFFF" stroke-width="2"/></g>',
"port":f'<g {S}><path d="M10 41V8h21M10 8l-4 4M31 8v18" fill="none"/><rect x="18" y="26" width="24" height="15" rx="2" fill="#F0726A"/><path d="M24 29v9M30 29v9M36 29v9" fill="none" stroke-width="2"/></g>',
"refinery":f'<g {S}><path d="M29.5 1c4 3 2 6 0 6s-4-3 0-6z" fill="#FF9A52"/><rect x="26" y="9" width="7" height="31" fill="#B9C3CF"/><path d="M6 40V26a9 4 0 0 1 18 0v14z" fill="#DDE3EA"/><rect x="34" y="29" width="8" height="11" fill="#9AA5B2"/><path d="M4 40h40" fill="none"/></g>',
"market":f'<g {S}><path d="M8 22v18M20 22v18M28 22v18M40 22v18M4 40h40" fill="none"/><path d="M4 22l6-10h12l2 10z" fill="#F0726A"/><path d="M24 22l2-10h12l6 10z" fill="#57C17F"/><rect x="8" y="29" width="12" height="5" fill="#F5B82E"/><rect x="28" y="29" width="12" height="5" fill="#FF9CB0"/></g>',
"skyscraper":f'<g {S}><path d="M24 8V2M8 42h32" fill="none"/><rect x="17" y="13" width="14" height="29" fill="#8FD0E8"/><rect x="13" y="8" width="22" height="7" rx="3.5" fill="#5B9BD5"/><path d="M21 21h6M21 28h6M21 35h6" fill="none" stroke-width="2"/></g>',
# regioni
"plains":f'<g {S}><circle cx="35" cy="13" r="6" fill="#FFD23F"/><path d="M4 30q10-5 20 0t20 0v12H4z" fill="#C7E08A"/><path d="M12 30v-6M18 28v-6M30 30v-5" fill="none" stroke-width="2"/></g>',
"coast":f'<g {S}><circle cx="34" cy="12" r="6" fill="#FFD23F"/><path d="M4 24h40v18H4z" fill="#5BB6E0"/><path d="M4 24q9-7 18 0z" fill="#F2D59B"/><path d="M8 33q4-3 8 0t8 0 8 0 8 0" fill="none" stroke="#FFFFFF" stroke-width="2.5"/></g>',
"mountains":f'<g {S}><path d="M2 41 17 13l9 15 6-8 14 21z" fill="#9AA5B2"/><path d="M12 22.5 17 13l5 9-3 2-2-2-2 2z" fill="#FFFFFF" stroke-width="2"/></g>',
"hills":f'<g {S}><path d="M2 41c4-15 18-15 22 0z" fill="#8AD38A"/><path d="M17 41c4-20 23-20 29 0z" fill="#5DB863"/></g>',
# specializzazioni
"green":f'<g {S}><path d="M10 38C8 18 22 8 40 8c0 18-10 32-30 30z" fill="#57C17F"/><path d="M10 38 28 20" fill="none"/></g>',
"industrial":f'<g {S}><path d="M6 41V23l10 6v-6l10 6v-6l10 6V8h6v33z" fill="#E08A3C"/><rect x="12" y="33" width="5" height="5" fill="#FFE98A" stroke-width="2"/><rect x="23" y="33" width="5" height="5" fill="#FFE98A" stroke-width="2"/></g>',
"tourist":f'<g {S}><path d="M16 15l3-6h10l3 6" fill="#4CB8D9"/><rect x="6" y="15" width="36" height="25" rx="5" fill="#4CB8D9"/><circle cx="24" cy="27" r="7" fill="#FFF8EC"/><circle cx="35.5" cy="20.5" r="1.5" fill="#2B3440"/></g>',
# minigiochi
"mg_catch":f'<g {S}><path d="M17 4v6M31 4v6" fill="none"/><rect x="12" y="15" width="24" height="23" rx="3" fill="#E0A866"/><path d="M24 15v23M12 24h24" fill="none" stroke-width="2"/><path d="M8 44h32" fill="none"/></g>',
"mg_wheel":f'<g {S}><path d="M24 26V10a16 16 0 0 1 16 16z" fill="#F0726A"/><path d="M24 26H8a16 16 0 0 1 16-16z" fill="#5B9BD5"/><path d="M24 26v16A16 16 0 0 1 8 26z" fill="#F5B82E"/><path d="M24 26h16a16 16 0 0 1-16 16z" fill="#57C17F"/><path d="M19 3h10l-5 8z" fill="#2B3440"/></g>',
"mg_traffic":f'<g {S}><path d="M24 38v6" fill="none"/><rect x="15" y="4" width="18" height="34" rx="6" fill="#5B6573"/><circle cx="24" cy="12" r="4" fill="#F0726A"/><circle cx="24" cy="21" r="4" fill="#F2B233"/><circle cx="24" cy="30" r="4" fill="#57C17F"/></g>',
"mg_pipes":f'<g {S}><path d="M5 14h17a10 10 0 0 1 10 10v19H22V27a3 3 0 0 0-3-3H5z" fill="#7FB0E0"/><path d="M38 5c4 5 4 8 0 9-4-1-4-4 0-9z" fill="#5BB6E0" stroke-width="2"/></g>',
"mg_blackout":f'<g {S}><path d="M16 30c-6-5-6-22 8-22s14 17 8 22v4H16z" fill="#FFE98A"/><path d="M18 38h12M20 42h8" fill="none"/><path d="M25 15l-4 6h5l-3 6" fill="none" stroke-width="2"/></g>',
"mg_match3":f'<g {S}><path d="M9 18q1-4 3-5M23 18q1-4 3-5M37 18q1-4 3-5" fill="none" stroke-width="2"/><circle cx="10" cy="25" r="7" fill="#F0726A"/><circle cx="24" cy="25" r="7" fill="#F0726A"/><circle cx="38" cy="25" r="7" fill="#F0726A"/><path d="M4 38h40" fill="none"/></g>',
"mg_plan":f'<g {S}><path d="M8 6h12v24h12v12H8z" fill="#A98BF0"/><path d="M8 18h12M8 30h12M20 30v12" fill="none" stroke-width="2"/><path d="M38 6v12M34 14l4 4 4-4" fill="none"/></g>',
"mg_lottery":f'<g {S}><rect x="5" y="9" width="36" height="28" rx="4" fill="#FFF8EC"/><rect x="10" y="14" width="26" height="12" rx="2" fill="#B9C3CF"/><path d="M11 32h14" fill="none" stroke-width="2"/><circle cx="37" cy="35" r="8" fill="#F5B82E"/></g>',
"mg_drone":f'<g {S}><path d="M18 21 11 14M30 21l7-7M18 29l-7 7M30 29l7 7" fill="none"/><path d="M4 12h14M30 12h14M4 37h14M30 37h14" fill="none"/><rect x="16" y="18" width="16" height="13" rx="4" fill="#5B9BD5"/><circle cx="24" cy="24.5" r="3" fill="#2B3440"/></g>',
"mg_bike":f'<g {S}><rect x="27" y="9" width="12" height="9" rx="2" fill="#E0A866"/><circle cx="11" cy="33" r="8" fill="none"/><circle cx="37" cy="33" r="8" fill="none"/><path d="M11 33l8-13h12l6 13M19 20l6 13h12M16 15h7M31 20v-2" fill="none"/></g>',
}
GROUPS=[
("Risorse",[("coins","Monete"),("materials","Materiali"),("residents","Residenti"),("energy","Energia"),("happiness","Felicità"),("prestige","Punti prestigio"),("specpoints","Punti specializzazione"),("tokens","Gettoni")]),
("Interfaccia",[("objectives","Obiettivi"),("achievements","Traguardi"),("menu","Menu"),("close","Chiudi"),("settings","Impostazioni"),("language","Lingua"),("lock","Bloccato"),("check","Completato"),("clock","Tempo"),("warning","Non collegato")]),
("Strumenti",[("select","Seleziona"),("bulldozer","Bulldozer"),("move","Sposta"),("upgrade","Migliora"),("view","Vista")]),
("Viste",[("view_normal","Normale"),("view_happiness","Felicità"),("view_energy","Energia"),("view_connections","Collegamenti")]),
("Edifici",[("road","Strada"),("house","Casa"),("shop","Negozio"),("sawmill","Fabbrica"),("powerplant","Centrale elettrica"),("park","Parco"),("solarfarm","Campo solare"),("watertower","Torre idrica"),("port","Porto container"),("refinery","Raffineria"),("market","Piazza del mercato"),("skyscraper","Grattacielo panoramico")]),
("Regioni",[("plains","Pianura"),("coast","Costa"),("mountains","Montagne"),("hills","Colline")]),
("Specializzazioni",[("green","Città verde"),("industrial","Città industriale"),("tourist","Città turistica")]),
("Minigiochi",[("mg_catch","Presa al volo"),("mg_wheel","Ruota della fiera"),("mg_traffic","Traffico all'incrocio"),("mg_pipes","Collega i tubi"),("mg_blackout","Blackout"),("mg_match3","Tris al mercato"),("mg_plan","Piano del quartiere"),("mg_lottery","Lotteria cittadina"),("mg_drone","Foto col drone"),("mg_bike","Consegne in bici")]),
]
def svg(name,size):
    return f'<svg width="{size}" height="{size}" viewBox="0 0 48 48" aria-hidden="true">{I[name]}</svg>'

