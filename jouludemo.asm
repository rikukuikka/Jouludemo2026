; =====================================================================
;  JOULUDEMO - lumisade MSX1:lle (Screen 2, 16 kt ROM)
;
;  Kääntö:   make  (sjasmplus --raw=jouludemo.rom jouludemo.asm)
;  Ajo:      make run
;
;  Kuu, tähdet ja teksti ovat taustagrafiikkaa, joten kaikki 32 spriteä ovat
;  lumihiutaleita. Hiutaleen "kärki" on spriten alin keskimmäinen
;  pikseli (sarake 3, rivi 7). Kun kärki osuu tekstiin, lumeen tai
;  alalaitaan, sprite vapautuu ja tilalle jää valkoinen 3x3-plusmerkki,
;  jonka alin pikseli on kärjen kohdalla. Sivuhaarojen alle jäävät
;  mustat pikselit täytetään, joten lumeen ei jää reikiä.
; =====================================================================

; ---- Säädettävät arvot ----------------------------------------------
NOPEUS:         equ 1           ; ruutupäivityksiä yhtä pikseliä kohti (1 = nopein)
SPRITEVALI:     equ 6           ; uusi hiutale näin monen pikselin välein
                                ; 192 riviä / 32 spriteä = 6 on tihein tasainen väli
VALUMA:         equ 4           ; lumi valuu enintään näin monta pikseliä alaspäin
                                ; viistoon, jolloin syntyy kinoksia (0 = ei valu)
TAYTTO:         equ 8           ; plussan haaran alta täytetään enintään näin monta
                                ; pikseliä; syvemmän kuopan päälle ei tule haaraa
TEKSTIVARI:     equ 8           ; tekstin väri aluksi (8 = punainen, 15 = valkoinen);
                                ; 8 pikselin pätkä valkenee, kun siihen osuu lunta
LUMIRAJA:       equ 64          ; kun lumi yltää tälle riville, alkaa alusta
                                ; (jaollinen 8:lla, kuun alareunan alapuolella)

; ---- BIOS -----------------------------------------------------------
DISSCR:         equ 0041h
ENASCR:         equ 0044h
WRTVDP:         equ 0047h
WRTVRM:         equ 004Dh
FILVRM:         equ 0056h
LDIRVM:         equ 005Ch
INIGRP:         equ 0072h

CLIKSW:         equ 0F3DBh
RG1SAV:         equ 0F3E0h
FORCLR:         equ 0F3E9h
JIFFY:          equ 0FC9Eh
HKEYI:          equ 0FD9Ah
HTIMI:          equ 0FD9Fh

VDPDATA:        equ 98h
VDPCTRL:        equ 99h

; ---- VRAM (Screen 2:n oletuspaikat) ---------------------------------
VKUVIOT:        equ 0000h
VSPRATTR:       equ 1B00h
VVARIT:         equ 2000h
VSPRKUVIOT:     equ 3800h

; ---- RAM (riittää 8 kt:n kone) --------------------------------------
; VARJO on kopio kuvioalueen riveistä LUMIRAJA-191. Osumat tarkistetaan
; siitä, jolloin VRAMia ei tarvitse lukea.
VARJO:          equ 0E000h      ; 4096 tavua, 256 tavun rajalla
VARJOSIVU:      equ VARJO/256-LUMIRAJA/8

HIUTALEET:      equ 0F000h      ; 32 * 8 tavua
H_TILA:         equ 0           ; 0 = vapaa, 1 = putoaa
H_Y:            equ 1           ; kärjen rivi
H_X:            equ 2           ; kärjen sarake
H_ALKUX:        equ 3           ; lähtösarake
H_VAIHE:        equ 4           ; kohta heilahdustaulukossa (0-127)
H_ASKEL:        equ 5           ; heilahduksen nopeus (2-5)
H_KUVIO:        equ 6           ; spriten kuvio (0-2)

ATTR:           equ 0F100h      ; sprite-attribuutit, 32 * 4 tavua
JONOKOKO:       equ 48          ; näin monta pikseliä ehtii VRAMiin pystypaluussa
PIKSELIT:       equ 0F180h      ; jono: VRAM-osoite (2) + tavu (1)
PIKSELEITA:     equ PIKSELIT+JONOKOKO*3 ; jonon pituus
JONOLOPPU:      equ PIKSELEITA+1 ; osoitin jonon loppuun
SARAKKEET:      equ JONOLOPPU+2 ; 32 sarakkeen "pussi"
SARAKKEITA:     equ SARAKKEET+32 ; käyttämättömiä sarakkeita jäljellä
SIEMEN:         equ SARAKKEITA+1 ; satunnaisluku
AJASTIN:        equ SIEMEN+2    ; pikseleitä seuraavaan hiutaleeseen
MUUTTUJAT:      equ HIUTALEET
MUUTTUJIA:      equ AJASTIN+1-HIUTALEET
PINO:           equ 0F380h

; =====================================================================
                org 4000h
                db "AB"
                dw alku,0,0,0,0,0,0

bitit:          db 80h,40h,20h,10h,08h,04h,02h,01h      ; osoite 4010h

                ds 4080h-$
; Sivuheilahdus, siniaalto -3...+3
aalto:
                db  0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 2, 2, 2, 2, 2
                db  2, 2, 2, 2, 2, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3
                db  3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 2, 2, 2, 2
                db  2, 2, 2, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0
                db  0, 0, 0, 0,-1,-1,-1,-1,-1,-1,-1,-2,-2,-2,-2,-2
                db -2,-2,-2,-2,-2,-3,-3,-3,-3,-3,-3,-3,-3,-3,-3,-3
                db -3,-3,-3,-3,-3,-3,-3,-3,-3,-3,-3,-3,-2,-2,-2,-2
                db -2,-2,-2,-2,-2,-2,-1,-1,-1,-1,-1,-1,-1, 0, 0, 0

; =====================================================================
alku:
                di
                ld sp,PINO
                ld a,0C9h               ; levyaseman ym. keskeytyskoukut pois
                ld (HTIMI),a
                ld (HKEYI),a
                xor a
                ld (CLIKSW),a
                ld a,r
                ld h,a
                ld a,(JIFFY)
                ld l,a
                set 0,l                 ; siemen ei saa olla nolla
                ld (SIEMEN),hl

; ---- Kuvan alustus --------------------------------------------------
aloita:
                di
                ld sp,PINO
                ld hl,(SIEMEN)          ; siemen säilyy uuteen kierrokseen
                push hl
                ld hl,MUUTTUJAT
                ld de,MUUTTUJAT+1
                ld bc,MUUTTUJIA-1
                ld (hl),0
                ldir
                pop hl
                ld (SIEMEN),hl
                ld hl,PIKSELIT
                ld (JONOLOPPU),hl
                ld a,1
                ld (AJASTIN),a

                ld hl,010Fh             ; FORCLR = 15, BAKCLR = 1
                ld (FORCLR),hl
                ld a,1
                ld (FORCLR+2),a         ; BDRCLR = 1
                call INIGRP
                call DISSCR
                ld a,(RG1SAV)
                and 0FCh                ; 8x8-spritet, ei suurennusta
                ld b,a
                ld c,1
                call WRTVDP
                ld bc,0F107h            ; reuna mustaksi
                call WRTVDP

                ld hl,VKUVIOT
                ld bc,1800h
                xor a
                call FILVRM
                ld hl,VVARIT
                ld bc,1800h
                ld a,0F1h               ; valkoinen mustalla
                call FILVRM
                ld hl,spritekuviot
                ld de,VSPRKUVIOT
                ld bc,24
                call LDIRVM

                ld hl,kuu               ; kuu merkkirivi kerrallaan
                ld de,VKUVIOT+KUURIVI*256+KUUSARAKE*8
                ld b,KUUKORKEUS
kuu1:           push bc
                push hl
                push de
                ld bc,KUULEVEYS*8
                call LDIRVM
                pop de
                pop hl
                ld bc,KUULEVEYS*8
                add hl,bc
                inc d
                pop bc
                djnz kuu1

; Tähdet piirretään vain VRAMiin, ei varjoon. Siksi hiutaleet putoavat
; niiden ohi, ja nouseva lumi peittää ne.
                ld hl,tahdet
                ld b,TAHTIA
tahti1:         ld d,(hl)               ; sarake
                inc hl
                ld e,(hl)               ; rivi
                inc hl
                push hl
                push bc
                call pikseli            ; HL = varjo-osoite, C = bitti
                ld a,h
                sub VARJOSIVU           ; varjo-osoite -> VRAM-osoite
                ld h,a
                ld a,c
                call WRTVRM
                pop bc
                pop hl
                djnz tahti1

                ld hl,teksti
                ld de,VKUVIOT+TEKSTIRIVI*256
                ld bc,TEKSTIKORKEUS*256
                call LDIRVM
                ld hl,VVARIT+TEKSTIRIVI*256
                ld bc,TEKSTIKORKEUS*256
                ld a,TEKSTIVARI*16+1    ; tekstin väri mustalla
                call FILVRM

                ld hl,VARJO             ; sama teksti osumatarkistusta varten
                ld de,VARJO+1
                ld bc,32*(192-LUMIRAJA)-1
                ld (hl),0
                ldir
                ld hl,teksti
                ld de,256*(VARJOSIVU+TEKSTIRIVI)
                ld bc,TEKSTIKORKEUS*256
                ldir

; Valmis kinos tekstin alle: sekä varjoon että VRAMiin, joten uusi lumi
; kasautuu sen päälle.
                ld hl,kinos
                ld d,0                  ; sarake
kinos1:         ld e,(hl)               ; kinoksen ylin rivi
                inc hl
                push hl
kinos2:         call pikseli            ; HL = varjo-osoite, C = bitti
                ld a,(hl)
                or c
                ld (hl),a
                ld c,a
                ld a,h
                sub VARJOSIVU           ; varjo-osoite -> VRAM-osoite
                ld h,a
                ld a,c
                call WRTVRM
                ld a,h
                add a,VVARIT/256
                ld h,a
                ld a,0F1h               ; pätkä punaisesta valkoiseksi
                call WRTVRM
                inc e
                ld a,e
                cp 192
                jr nz,kinos2
                pop hl
                inc d
                jr nz,kinos1

                call rakenna_attr
                call vie_vram
                call ENASCR
                ei

; ---- Pääsilmukka ----------------------------------------------------
silmukka:
                ld b,NOPEUS
odota:          ld hl,JIFFY
                ld a,(hl)
odota1:         halt
                cp (hl)
                jr z,odota1
                djnz odota

                call vie_vram           ; heti pystypaluun alussa
                call liikuta
                call uusi_hiutale
                call rakenna_attr
                jr silmukka

; ---- Attribuutit ja uudet lumipikselit VRAMiin ----------------------
vie_vram:
                di
                ld hl,ATTR
                xor a                   ; VSPRATTR:n alatavu on 0
                out (VDPCTRL),a
                ld a,VSPRATTR/256+40h
                out (VDPCTRL),a
                ld bc,8000h+VDPDATA     ; 128 tavua
                otir

                ld a,(PIKSELEITA)
                or a
                jr z,vie2
                ld b,a
                ld hl,PIKSELIT
vie1:           ld e,(hl)
                inc hl
                ld d,(hl)
                inc hl
                ld a,e                  ; kuviotavu
                out (VDPCTRL),a
                ld a,d
                or 40h
                out (VDPCTRL),a
                ld a,(hl)
                inc hl
                out (VDPDATA),a
                ld a,e                  ; saman pätkän väri valkoiseksi
                out (VDPCTRL),a
                ld a,d
                or VVARIT/256+40h
                out (VDPCTRL),a
                ld a,0F1h
                out (VDPDATA),a
                djnz vie1
                xor a
                ld (PIKSELEITA),a
                ld hl,PIKSELIT
                ld (JONOLOPPU),hl
vie2:           ei
                ret

; ---- Hiutaleiden liike ----------------------------------------------
liikuta:
                ld ix,HIUTALEET
                ld b,32
liik1:          push bc
                ld a,(ix+H_TILA)
                or a
                call nz,liikuta_yksi
                ld bc,8
                add ix,bc
                pop bc
                djnz liik1
                ret

liikuta_yksi:
                ld e,(ix+H_Y)           ; E = rivi
                ld a,(ix+H_VAIHE)       ; heilahduksen seuraava vaihe
                add a,(ix+H_ASKEL)
                and 7Fh
                ld (ix+H_VAIHE),a
                add a,aalto-4000h
                ld l,a
                ld h,aalto/256
                ld a,(hl)               ; -3...+3
                add a,(ix+H_ALKUX)      ; tavoitesarake
                ld d,(ix+H_X)
                cp d
                jr z,pysty              ; ei sivuliikettä
                jr c,vasen
                inc d                   ; enintään pikseli kerrallaan
                jr sivu
vasen:          dec d
sivu:           ld a,e
                cp LUMIRAJA
                jr c,sivu_ok
                call pikseli            ; onko vieressä lunta tai kirjain?
                jr nz,pysty             ; on, ei siirrytä sivulle
sivu_ok:        ld (ix+H_X),d

pysty:          ld d,(ix+H_X)
                ld a,e
                cp 191
                jr z,osuma              ; alalaita
                inc e
                cp LUMIRAJA
                jr c,putoa              ; kuun korkeudella ei osumia
                call pikseli
                jr nz,osuma_alla
putoa:          ld (ix+H_Y),e
                ret

osuma_alla:     dec e
osuma:          ld a,e
                cp LUMIRAJA+2           ; plussa yltää kaksi riviä ylemmäs
                jp c,aloita             ; ruutu täynnä lunta, alusta
                ld a,(PIKSELEITA)
                cp JONOKOKO-2*TAYTTO-4 ; mahtuuko plussa vielä jonoon?
                ret nc                  ; ei, hiutale odottaa seuraavaan ruutuun
                ld a,VALUMA
                or a
                call nz,valuta
pohjaan:        ld a,e                  ; valunut hiutale putoaa vielä pohjaan asti,
                cp 191                  ; ettei se jää ilmaan roikkumaan
                jr z,pohjalla
                inc e
                call pikseli
                jr z,pohjaan
                dec e
pohjalla:
                ld (ix+H_TILA),0        ; sprite vapautuu

; Plusmerkki, jonka alin pikseli on kärjen kohdalla (D = sarake, E = rivi)
                call valkaise           ; alin
                dec e
                call valkaise           ; keskikohta
                ld a,d
                or a
                jr z,plus1              ; ruudun vasen reuna
                dec d
                call haara
                inc d
plus1:          inc d
                call nz,haara           ; 0 = ruudun oikea reuna
                dec d
                dec e                   ; ylin
; Valkaisee pikselin D,E varjossa ja vie sen jonoon. DE säilyy.
valkaise:
                call pikseli            ; HL = varjo-osoite, C = bitti
                ret nz                  ; on jo valkoinen
                push de
                ld a,(hl)
                or c
                ld (hl),a
                ld c,a
                ld a,h
                sub VARJOSIVU           ; varjo-osoite -> VRAM-osoite
                ld d,a
                ld e,l
                ld hl,(JONOLOPPU)
                ld (hl),e
                inc hl
                ld (hl),d
                inc hl
                ld (hl),c
                inc hl
                ld (JONOLOPPU),hl
                ld hl,PIKSELEITA
                inc (hl)
                pop de
                ret

; Plussan sivuhaara (D = sarake, E = rivi) ja sen alla oleva tyhjä
; seuraavaan valkoiseen tai alalaitaan asti. DE säilyy.
haara:
                push de
                ld b,TAYTTO+1
haara1:         push bc
                call pikseli
                pop bc
                jr nz,haara2            ; E = ylin valkoinen rivi
                inc e
                ld a,e
                cp 192
                jr z,haara2             ; alalaita
                djnz haara1
                pop de                  ; liian syvä, ei haaraa
                ret
haara2:         ld a,e
                pop de
                sub e
                ret z                   ; haaran kohta on jo valkoinen
                ld b,a
                push de
haara3:         push bc
                call valkaise
                pop bc
                inc e
                djnz haara3
                pop de
                ret

; Valuttaa lumipikseliä (D = sarake, E = rivi) viistoon alaspäin
; enintään A askelta, kunnes se ei enää pääse alemmas.
valuta:
                ld b,a
valuta1:        ld a,e
                cp 191
                ret z
                push bc
                bit 0,(ix+H_VAIHE)      ; satunnainen puoli ensin
                jr z,valuta2
                call vasemmalle
                jr nc,valuta3
                call oikealle
                jr valuta3
valuta2:        call oikealle
                jr nc,valuta3
                call vasemmalle
valuta3:        pop bc
                ret c                   ; kumpikaan puoli ei ole vapaa
                djnz valuta1
                ret

; Siirto viistoon alas. NC = siirtyi, C = ei mahdu (DE ennallaan)
vasemmalle:     ld a,d
                or a
                scf
                ret z                   ; ruudun reuna
                dec d
                call vapaa
                ret nc
                inc d
                ret
oikealle:       ld a,d
                inc a
                scf
                ret z
                inc d
                call vapaa
                ret nc
                dec d
                ret
vapaa:          call pikseli            ; sivulla ja sen alla pitää olla tilaa
                scf
                ret nz
                inc e
                call pikseli            ; nollaa carryn
                ret z
                dec e
                scf
                ret

; D = sarake, E = rivi (>= LUMIRAJA)
; -> HL = tavun osoite varjossa, C = bittimaski, NZ jos pikseli on valkoinen
pikseli:
                ld a,e
                rrca
                rrca
                rrca
                and 1Fh
                add a,VARJOSIVU
                ld h,a
                ld a,e
                xor d
                and 7
                xor d                   ; (sarake & F8h) | (rivi & 7)
                ld l,a
                ld a,d
                and 7
                add a,bitit-4000h
                ld c,a
                ld b,bitit/256
                ld a,(bc)
                ld c,a
                and (hl)
                ret

; ---- Uusi hiutale ylälaitaan ----------------------------------------
uusi_hiutale:
                ld hl,AJASTIN
                dec (hl)
                ret nz
                ld (hl),1               ; jos vapaata ei ole, yritä heti uudestaan
                ld ix,HIUTALEET
                ld de,8
                ld b,32
uusi1:          ld a,(ix+H_TILA)
                or a
                jr z,uusi2
                add ix,de
                djnz uusi1
                ret

uusi2:          ld (hl),SPRITEVALI
                call arvo_sarake
                add a,a
                add a,a
                add a,a
                ld b,a
                call satunnainen        ; tarkka kohta sarakkeen sisällä
                and 7
                add a,b
                cp 3                    ; heilahdus pysyy ruudulla
                jr nc,uusi3
                ld a,3
uusi3:          cp 253
                jr c,uusi4
                ld a,252
uusi4:          ld (ix+H_ALKUX),a
                ld c,a
                call satunnainen
                and 7Fh
                ld (ix+H_VAIHE),a
                add a,aalto-4000h
                ld l,a
                ld h,aalto/256
                ld a,(hl)
                add a,c
                ld (ix+H_X),a
                call satunnainen
                and 3
                add a,2
                ld (ix+H_ASKEL),a
uusi5:          call satunnainen
                and 3
                cp 3
                jr z,uusi5
                ld (ix+H_KUVIO),a
                ld (ix+H_Y),0
                ld (ix+H_TILA),1
                ret

; Arpoo sarakkeen 0-31 niistä, joita ei ole vielä käytetty.
; Kun kaikki on käytetty, pussi täytetään uudestaan. -> A
arvo_sarake:
                ld a,(SARAKKEITA)
                or a
                jr nz,arvo2
                ld hl,SARAKKEET
arvo1:          ld (hl),a
                inc hl
                inc a
                cp 32
                jr nz,arvo1
arvo2:          ld c,a                  ; C = jäljellä n kpl
                dec a
                ld (SARAKKEITA),a
                call satunnainen
                ld e,a                  ; A = satunnainen * n / 256
                ld d,0
                ld hl,0
                ld b,c
arvo3:          add hl,de
                djnz arvo3
                ld e,h
                ld hl,SARAKKEET
                ld b,0
                dec c
                push hl
                add hl,bc
                ld b,(hl)               ; pussin viimeinen sarake
                pop hl
                add hl,de
                ld a,(hl)               ; arvottu sarake
                ld (hl),b               ; viimeinen sen tilalle
                ret

; 16-bittinen xorshift. -> A, muuttaa HL
satunnainen:
                ld hl,(SIEMEN)
                ld a,h
                rra
                ld a,l
                rra
                xor h
                ld h,a
                ld a,l
                rra
                ld a,h
                rra
                xor l
                ld l,a
                xor h
                ld h,a
                ld (SIEMEN),hl
                ret

; ---- Sprite-attribuutit hiutaleista ---------------------------------
rakenna_attr:
                ld ix,HIUTALEET
                ld hl,ATTR
                ld de,8
                ld b,32
attr1:          ld a,(ix+H_TILA)
                or a
                jr nz,attr2
                ld (hl),209             ; piiloon (208 lopettaisi listan)
                inc hl
                inc hl
                inc hl
                inc hl
                jr attr4
attr2:          ld a,(ix+H_Y)
                sub 8                   ; kärki rivillä 7, VDP lisää yhden
                ld (hl),a
                inc hl
                ld c,0Fh                ; valkoinen
                ld a,(ix+H_X)
                sub 3                   ; kärki sarakkeessa 3
                jr nc,attr3
                add a,32                ; vasemman reunan yli: EC-bitti
                ld c,8Fh
attr3:          ld (hl),a
                inc hl
                ld a,(ix+H_KUVIO)
                ld (hl),a
                inc hl
                ld (hl),c
                inc hl
attr4:          add ix,de
                djnz attr1
                ret

; =====================================================================
;  Grafiikka
; =====================================================================
; Kolme hiutaletta. Alin keskipikseli (sarake 3, rivi 7) on kärki.
spritekuviot:
                db 00000000b
                db 00010000b
                db 01010100b
                db 00111000b
                db 11111110b
                db 00111000b
                db 01010100b
                db 00010000b

                db 00000000b
                db 00010000b
                db 00101000b
                db 01010100b
                db 10111010b
                db 01010100b
                db 00101000b
                db 00010000b

                db 00000000b
                db 00000000b
                db 00000000b
                db 00010000b
                db 00101000b
                db 01010100b
                db 00101000b
                db 00010000b

; Tähdet: sarake, rivi. Kuun ja tekstin alueelle ei saa laittaa, eikä
; kahta tähteä samaan 8 pikselin pätkään.
tahdet:
                db 189,  7, 107, 21, 131, 25, 205, 26
                db 175, 27,  83, 28, 225, 33, 218, 50
                db 104, 56, 240, 58, 199, 61, 168, 62
                db 140, 66,  72, 74, 210, 76, 178, 81
                db 249, 82,  84, 90, 124, 96,  23, 97
                db 235, 99, 211,100, 186,102,  87,108
                db 151,108, 116,123,  87,126, 213,129
                db 249,129,  27,130, 141,131,  70,134
TAHTIA:         equ ($-tahdet)/2

; Valmiin kinoksen ylin rivi joka sarakkeessa. Kinos ei saa yltää samaan
; 8 pikselin pätkään tekstin kanssa, koska pätkä muuttuisi valkoiseksi.
kinos:
                db 176,176,176,176,176,176,176,176,176,176,176,177,177,177,177,177
                db 177,177,177,177,177,178,178,178,178,178,177,178,178,178,179,179
                db 179,180,180,180,181,181,181,182,182,182,182,182,182,182,182,182
                db 182,182,182,182,182,182,182,182,182,181,181,181,180,180,180,180
                db 180,180,180,180,181,181,181,181,181,181,181,181,181,181,181,181
                db 181,181,181,181,181,180,180,180,180,179,179,179,179,178,178,178
                db 178,178,178,177,177,177,177,177,177,177,177,177,177,177,177,177
                db 177,177,178,178,178,178,179,179,179,180,180,180,181,181,181,182
                db 182,182,182,182,182,182,182,182,182,181,181,181,180,180,180,180
                db 180,179,179,179,178,178,178,177,177,177,176,176,176,176,177,177
                db 177,177,178,178,178,179,179,179,180,180,180,180,181,181,181,181
                db 182,182,182,182,182,182,182,182,182,182,182,182,182,182,182,182
                db 181,181,181,181,181,181,180,180,180,180,180,180,180,180,180,180
                db 180,180,180,180,180,180,180,180,180,180,180,180,180,180,180,180
                db 181,181,181,180,180,180,180,180,180,180,180,179,179,179,179,179
                db 178,178,178,177,177,177,177,176,176,176,176,175,175,175,175,175

; Kuu, 48x48 pikseliä
KUURIVI:        equ 1
KUUSARAKE:      equ 2
KUULEVEYS:      equ 6
KUUKORKEUS:     equ 6
kuu:
                ; merkkirivi 0
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,003h,007h,01Fh,03Fh,07Fh
                db 000h,003h,07Eh,0FCh,0F8h,0F0h,0E0h,0E0h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                ; merkkirivi 1
                db 000h,001h,003h,007h,007h,00Fh,01Fh,01Fh
                db 0FFh,0FFh,0FFh,0FFh,0FFh,0FFh,0FFh,0FFh
                db 0C0h,0C0h,080h,080h,080h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                ; merkkirivi 2
                db 01Fh,03Fh,03Fh,03Fh,03Fh,03Fh,07Fh,07Fh
                db 0FFh,0FFh,0FFh,0FFh,0FFh,0FFh,0FFh,0FFh
                db 000h,000h,000h,000h,000h,000h,080h,080h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                ; merkkirivi 3
                db 07Fh,07Fh,03Fh,03Fh,03Fh,03Fh,03Fh,01Fh
                db 0FFh,0FFh,0FFh,0FFh,0FFh,0FFh,0FFh,0FFh
                db 080h,0C0h,0C0h,0E0h,0E0h,0F0h,0F8h,0FCh
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                ; merkkirivi 4
                db 01Fh,01Fh,00Fh,007h,007h,003h,001h,000h
                db 0FFh,0FFh,0FFh,0FFh,0FFh,0FFh,0FFh,0FFh
                db 0FEh,0FFh,0FFh,0FFh,0FFh,0FFh,0FFh,0FFh
                db 000h,000h,0C0h,0F0h,0FEh,0FFh,0FFh,0FFh
                db 000h,000h,000h,000h,000h,0FFh,0FFh,0FFh
                db 000h,000h,000h,000h,0E0h,0C0h,080h,000h
                ; merkkirivi 5
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 07Fh,03Fh,01Fh,007h,003h,000h,000h,000h
                db 0FFh,0FFh,0FFh,0FFh,0FFh,07Fh,003h,000h
                db 0FFh,0FFh,0FFh,0FFh,0FFh,0FEh,0C0h,000h
                db 0FEh,0FCh,0F8h,0E0h,0C0h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h

; "Hyvää joulua", 256x40 pikseliä
TEKSTIRIVI:     equ 18
TEKSTIKORKEUS:  equ 5
teksti:
                ; merkkirivi 0
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,001h,000h,000h,000h,000h
                db 000h,000h,000h,0FFh,07Fh,07Fh,07Eh,07Eh
                db 000h,000h,000h,0E3h,080h,000h,000h,000h
                db 000h,000h,000h,0FFh,0FFh,07Eh,07Eh,07Eh
                db 000h,000h,000h,0C0h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,003h,003h,007h
                db 000h,000h,000h,000h,000h,0C1h,0C1h,0C3h
                db 000h,000h,000h,000h,000h,0E0h,0E0h,0E0h
                db 000h,000h,000h,000h,000h,03Ch,03Ch,07Ch
                db 000h,000h,000h,000h,000h,01Eh,01Eh,03Eh
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,003h,007h,007h,007h,003h
                db 000h,000h,000h,080h,0C0h,0C0h,0C0h,080h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,003h,000h,000h,000h,000h
                db 000h,000h,01Ch,0FCh,078h,078h,078h,0F8h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                ; merkkirivi 1
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,001h,001h
                db 07Eh,07Eh,0FCh,0FCh,0FCh,0FCh,0F8h,0FFh
                db 000h,000h,000h,000h,001h,001h,001h,0FFh
                db 0FCh,0FCh,0FCh,0FCh,0F8h,0F8h,0F8h,0F0h
                db 000h,000h,000h,000h,00Eh,0FEh,03Eh,03Fh
                db 000h,000h,000h,000h,00Ch,01Eh,01Eh,01Eh
                db 000h,000h,000h,000h,01Ch,0FCh,03Ch,03Eh
                db 000h,000h,000h,000h,006h,00Fh,00Fh,00Fh
                db 003h,001h,000h,000h,000h,000h,003h,007h
                db 0C1h,080h,000h,000h,078h,0FDh,0E5h,0C7h
                db 0E0h,0C0h,000h,000h,030h,0E0h,0E0h,0E0h
                db 03Ch,018h,000h,000h,007h,00Fh,03Eh,07Ch
                db 01Eh,00Ch,000h,000h,083h,0DEh,05Eh,07Eh
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,003h,0FFh,01Fh,01Fh
                db 000h,000h,000h,000h,080h,080h,001h,003h
                db 000h,000h,000h,000h,01Fh,0F3h,0E1h,0C1h
                db 000h,000h,000h,000h,000h,0C3h,0E0h,0E0h
                db 000h,000h,000h,000h,07Ch,0FCh,0F8h,0F8h
                db 000h,000h,000h,000h,01Fh,01Fh,01Eh,01Eh
                db 000h,000h,001h,001h,001h,003h,003h,003h
                db 0F0h,0F0h,0F0h,0F0h,0E0h,0E1h,0E0h,0C0h
                db 000h,000h,000h,000h,03Eh,0FEh,07Ch,07Ch
                db 000h,000h,000h,000h,00Fh,00Fh,00Fh,00Fh
                db 000h,000h,000h,000h,080h,080h,000h,001h
                db 000h,000h,000h,000h,01Eh,03Fh,0F9h,0F1h
                db 000h,000h,000h,000h,00Ch,078h,078h,0F8h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                ; merkkirivi 2
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 001h,001h,003h,003h,003h,007h,007h,007h
                db 0FFh,0F0h,0F0h,0F0h,0F0h,0E0h,0E0h,0E0h
                db 0FFh,003h,003h,007h,007h,007h,007h,00Fh
                db 0F0h,0F0h,0F0h,0E0h,0E0h,0E0h,0E0h,0C0h
                db 01Fh,01Fh,01Fh,00Fh,00Fh,00Fh,00Fh,00Fh
                db 00Eh,004h,004h,004h,08Ch,088h,098h,090h
                db 01Eh,01Eh,01Eh,01Eh,01Eh,01Eh,01Eh,01Eh
                db 007h,006h,006h,00Ch,00Ch,018h,030h,060h
                db 00Fh,00Fh,01Fh,01Fh,03Eh,03Eh,07Eh,07Ch
                db 087h,083h,007h,007h,007h,007h,00Fh,00Fh
                db 0C0h,0C0h,0C1h,081h,083h,083h,007h,007h
                db 0F8h,0F8h,0F0h,0F0h,0E0h,0E0h,0E0h,0C0h
                db 07Ch,03Ch,07Ch,078h,078h,078h,0F0h,0F0h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 01Fh,01Fh,01Eh,03Eh,03Eh,03Eh,03Ch,07Ch
                db 007h,00Fh,00Fh,01Fh,01Fh,03Fh,03Fh,03Eh
                db 0C1h,081h,081h,003h,003h,003h,003h,003h
                db 0F0h,0F0h,0F1h,0F1h,0F1h,0F1h,0E3h,0E3h
                db 0F8h,0F0h,0F0h,0F0h,0F0h,0E0h,0E0h,0E1h
                db 03Eh,03Eh,03Ch,07Ch,07Ch,0F8h,0F8h,0F8h
                db 007h,007h,007h,007h,00Fh,00Fh,00Fh,00Fh
                db 0C0h,0C0h,0C0h,080h,080h,080h,001h,001h
                db 07Ch,078h,0F8h,0F8h,0F8h,0F0h,0F0h,0F0h
                db 01Fh,01Fh,01Eh,03Eh,03Eh,07Ch,07Ch,0FCh
                db 003h,003h,007h,007h,00Fh,00Fh,01Fh,01Fh
                db 0E1h,0E0h,0C1h,0C1h,081h,081h,083h,003h
                db 0F0h,0F0h,0F0h,0E0h,0E0h,0E0h,0C0h,0C0h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                ; merkkirivi 3
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 007h,00Fh,00Fh,00Fh,01Fh,03Fh,07Fh,000h
                db 0E0h,0C0h,0C0h,0C0h,0C0h,0E0h,0F8h,000h
                db 00Fh,00Fh,00Fh,01Fh,01Fh,03Fh,0FFh,000h
                db 0C0h,0C0h,0C0h,080h,080h,0C0h,0F0h,000h
                db 007h,007h,007h,007h,007h,007h,003h,007h
                db 0B0h,0A0h,0E0h,0C0h,0C0h,080h,000h,000h
                db 01Eh,01Fh,01Fh,01Fh,01Ch,018h,010h,000h
                db 0C0h,080h,000h,000h,000h,000h,000h,000h
                db 07Ch,07Ch,07Ch,07Eh,07Fh,03Fh,01Fh,000h
                db 01Fh,01Eh,03Eh,05Eh,0DFh,09Fh,00Eh,000h
                db 007h,027h,067h,047h,087h,003h,001h,000h
                db 0C1h,0C1h,0C3h,0E5h,0FDh,0F9h,0F0h,000h
                db 0F0h,0E2h,0E6h,0E4h,0F8h,0F0h,0E0h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,001h
                db 07Ch,07Ch,078h,0F8h,0F8h,0F8h,0F0h,0F0h
                db 03Eh,03Eh,03Eh,03Eh,01Eh,00Fh,003h,000h
                db 007h,007h,00Fh,00Fh,01Eh,03Ch,0F0h,000h
                db 0C3h,0C7h,087h,007h,007h,007h,003h,000h
                db 0C1h,0C2h,0C5h,0CDh,0F9h,0F1h,0E0h,000h
                db 0F8h,0F1h,0F3h,0F2h,0FCh,0F8h,0F0h,000h
                db 01Fh,01Fh,01Fh,01Fh,01Fh,01Fh,00Fh,000h
                db 001h,013h,033h,023h,0C3h,083h,001h,000h
                db 0E0h,0E1h,0E2h,0E6h,0FCh,0F8h,0F0h,000h
                db 0FCh,078h,0F9h,0F9h,0FEh,0FCh,078h,000h
                db 01Fh,09Fh,09Fh,01Fh,01Fh,00Fh,007h,000h
                db 007h,007h,00Fh,097h,0F7h,0E7h,0C3h,000h
                db 0C0h,088h,098h,090h,0E0h,0C0h,080h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                ; merkkirivi 4
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,007h,00Fh,00Fh,007h,000h,000h
                db 006h,00Ch,018h,0F0h,0E0h,080h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 001h,061h,0E3h,0E7h,0FFh,03Eh,000h,000h
                db 0E0h,0E0h,0C0h,080h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h
                db 000h,000h,000h,000h,000h,000h,000h,000h

                ds 8000h-$,0FFh         ; täyteen 16 kt:uun
                end
