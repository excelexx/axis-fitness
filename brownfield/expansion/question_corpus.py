 # -*- coding: utf-8 -*-
"""
Question-space corpus for the longitudinal human measurement system.
Emits a markdown classification table and computes the headline fractions.

Field legend
------------
vis   : Y externally visible | P partially / only via proxy | N not externally visible
stat  : target stationarity class
        PER persistent physical target (mole, scar, bony landmark)
        REC recurrent-at-same-site (acne at same follicle, flare at same plaque)
        MIG migratory (hives, bruises, transient oedema that moves)
        DIS distributional (density/count over a region, no individual identity)
        GLB global body/face shape
        EPH ephemeral (state of the day)
metric: E validated metric exists | O only an ordinal photonumeric/rater scale is defensible
        C must be constructed | X no defensible metric from imaging
scale : SF scale-free (ratio/angle/colour/count/fraction) | SN self-normalisable
        via an internal biological ruler | MS needs true metric scale (cm/mL)
dim   : 2D | 2.5D (needs relief/shading, not full mesh) | 3D
cap   : capture friction 1 (one casual selfie) .. 5 (studio / multi-view / hardware)
reach : S self-photographable | M needs mirror | H needs helper | X not capturable
snr   : D effect > noise at the stated horizon | M marginal | U undetectable
hor   : horizon at which snr is judged
reg   : 0 wellness | 1 boundary (phrasing decides) | 2 medical device / diagnostic claim
safe  : 0 | 1 appearance-anxiety exposure | 2 high risk (BDD/ED/paediatric imaging)
clar  : 1 if the compiler must ask a clarifying question rather than guess
prim  : primitive cluster ids
"""

Q = []
def q(id, dom, text, prov, target, vis, stat, metric, scale, dim, cap, reach,
      snr, hor, reg, safe, clar, prim, note=""):
    Q.append(dict(id=id, dom=dom, text=text, prov=prov, target=target, vis=vis,
                  stat=stat, metric=metric, scale=scale, dim=dim, cap=cap,
                  reach=reach, snr=snr, hor=hor, reg=reg, safe=safe, clar=clar,
                  prim=prim, note=note))

# ---------------------------------------------------------------- AESTHETICS
q("A01","AES","are my eye bags improving or is it just the lighting","idiom",
  "infraorbital hollow + lower lid contour","Y","GLB","O","SN","2.5D",2,"S","M","8 wk",0,1,1,
  ["P4","P7","P11","P13"],"Defensible metric is a 5-pt photonumeric scale (TIOHS/Merz IOH), not mm.")
q("A02","AES","does my jawline look sharper than 3 months ago or am I coping","idiom",
  "mandibular contour in silhouette","Y","GLB","C","SN","2D",2,"S","M","12 wk",0,1,1,
  ["P2","P3","P13"],"Confounded by weight, posture, head pitch, focal length.")
q("A03","AES","has my nose actually gotten smaller since I stopped touching it","idiom",
  "nasal width / projection","Y","PER","E","SN","2D",2,"S","U","any",0,2,0,
  ["P3"],"No mechanism; user belief. Effect zero, noise nonzero.")
q("A04","AES","is my under-eye hollowness getting worse with age","idiom",
  "infraorbital hollow","Y","GLB","O","SN","2.5D",2,"S","U","1 yr",0,1,0,
  ["P4","P7","P11"],"MRD1 ages ~0.2 mm/decade; photo LoA ~±0.5 mm.")
q("A05","AES","did the filler settle yet, one side looks bigger","idiom",
  "unilateral soft-tissue volume","Y","GLB","C","SN","3D",3,"S","D","2 wk",1,1,1,
  ["P10","P12"],"Contralateral control is contemporaneous -> registration-free.")
q("A06","AES","am I getting more hooded eyes","idiom","upper lid crease / MRD1",
  "Y","GLB","E","SN","2D",2,"S","U","1 yr",0,1,0,["P3","P11"],"")
q("A07","AES","do my nasolabial folds look deeper than last year","idiom",
  "nasolabial fold","Y","GLB","O","SF","2.5D",2,"S","M","1 yr",0,1,1,
  ["P7","P11"],"Expression-dependent; requires neutral-face gating.")
q("A08","AES","has my double chin reduced since I started mewing","idiom",
  "submental contour","Y","GLB","C","SN","2D",2,"S","M","6 mo",0,1,1,
  ["P2","P3"],"Dominated by weight change, not tongue posture.")
q("A09","AES","is my canthal tilt positive or negative","forum",
  "intercanthal axis angle","Y","PER","E","SF","2D",1,"S","D","cross-sectional",0,2,0,
  ["P3"],"Answerable but perspective-sensitive; a folk-metrology term.")
q("A10","AES","has my midface gotten longer","forum","midface height ratio",
  "Y","PER","E","SF","2D",2,"S","U","1 yr",0,2,0,["P3"],"Adult midface height is static.")
q("A11","AES","am I more symmetrical after chewing on both sides","idiom",
  "bilateral facial landmarks","Y","GLB","E","SF","2D",2,"S","U","6 mo",0,2,0,
  ["P3","P12"],"Perceptual threshold ~3.4 mm lay / 2.5 mm clinician.")
q("A12","AES","is my forehead less shiny than it used to be","idiom",
  "specular reflectance of forehead","Y","EPH","C","SF","2.5D",3,"S","U","any",0,0,1,
  ["P4","P7"],"Sebum has a strong diurnal cycle; single captures meaningless.")
q("A13","AES","did my lips get thinner","idiom","vermilion height",
  "Y","GLB","E","SN","2D",2,"S","M","2 yr",0,1,0,["P3","P11"],"")
q("A14","AES","are my cheekbones more visible now that I lost weight","idiom",
  "malar shading gradient","Y","GLB","C","SF","2.5D",2,"S","D","12 wk",0,1,0,
  ["P7","P13"],"Real but is a weight proxy, not a bone change.")
q("A15","AES","do I look better or worse than last year, honestly","idiom",
  "global appearance","Y","GLB","X","SF","2D",1,"S","U","1 yr",0,2,1,
  [],"Ground truth is other people's perception. Refuse or reframe.")

# ------------------------------------------------------- FITNESS/HYPERTROPHY
q("F01","FIT","are my delts actually growing or is it just the pump","reddit-idiom",
  "deltoid girth / silhouette width","Y","GLB","E","SN","2D",2,"M","M","12 wk",0,0,1,
  ["P2","P9","P13"],"Acute exercise raises muscle thickness ~10%: must gate on time-since-training.")
q("F02","FIT","is my shoulder-to-waist ratio improving","idiom","biacromial/waist widths",
  "Y","GLB","E","SF","2D",1,"M","D","12 wk",0,0,0,["P2","P3"],"Fully scale-free. MVP-grade.")
q("F03","FIT","my left arm looks smaller than my right, is that real","idiom",
  "bilateral arm girth","Y","GLB","E","SF","2D",2,"M","D","single session",0,0,0,
  ["P2","P12"],"Contemporaneous bilateral -> no longitudinal registration needed.")
q("F04","FIT","am I more vascular than last month","idiom","superficial vein visibility",
  "Y","EPH","C","SF","2D",3,"M","U","4 wk",0,0,1,["P7"],"Vasodilation state swamps adiposity change.")
q("F05","FIT","have my calves grown at all in a year","idiom","calf girth",
  "Y","GLB","E","SN","2D",2,"H","M","1 yr",0,0,0,["P2","P9"],"")
q("F06","FIT","is my chest getting fuller or just puffier","idiom","chest contour",
  "Y","GLB","C","SF","2.5D",2,"M","M","6 mo",1,1,1,["P2","P7"],"Gynecomastia phrasing = medical boundary.")
q("F07","FIT","did I lose muscle during my cut","idiom","lean mass",
  "P","GLB","C","SF","2D",2,"M","M","8 wk",0,1,1,["P2","P9"],"DXA LSC for fat mass is ~2.3 kg; photos cannot beat that.")
q("F08","FIT","are my abs more visible or is the lighting just better","reddit-idiom",
  "abdominal relief","Y","GLB","C","SF","2.5D",2,"M","M","8 wk",0,1,0,
  ["P7","P13"],"The question literally names the confound. Illumination normalisation is the product.")
q("F09","FIT","is my lat spread wider","idiom","torso width at lats",
  "Y","GLB","E","SF","2D",2,"H","M","12 wk",0,0,1,["P2"],"Pose-dependent; needs a repeatable pose contract.")
q("F10","FIT","I weigh the same but do I look leaner (recomp)","idiom",
  "silhouette shape at constant weight","Y","GLB","C","SF","2D",2,"M","D","16 wk",0,1,0,
  ["P2","P13"],"Scale-free and high value: the scale can't answer it, so the product adds real information.")
q("F11","FIT","is my glute shelf improving","idiom","lateral gluteal contour",
  "Y","GLB","C","SF","2D",2,"H","M","16 wk",0,1,1,["P2"],"Lateral view + helper/mirror.")
q("F12","FIT","did my traps get bigger from shrugs","idiom","neck-shoulder slope angle",
  "Y","GLB","C","SF","2D",2,"M","M","12 wk",0,0,0,["P2","P3"],"")
q("F13","FIT","is my forearm bigger after grip training","idiom","forearm girth",
  "Y","GLB","E","SN","2D",2,"S","M","12 wk",0,0,0,["P2","P9"],"")
q("F14","FIT","am I actually progressing or has it been the same photo for 6 months","idiom",
  "whole physique","Y","GLB","C","SF","2D",2,"M","D","6 mo",0,1,1,
  ["P2","P13"],"The archetypal question. Answerable as a composite change statistic.")

# --------------------------------------------------------- WEIGHT / COMPOSITION
q("W01","WGT","am I actually losing fat or just water","idiom","fat vs fluid",
  "P","GLB","X","SF","2D",2,"M","U","1 wk",1,1,1,[],"Imaging cannot separate these. Refuse; suggest a longer window.")
q("W02","WGT","the scale hasn't moved but do I look different","idiom","silhouette",
  "Y","GLB","C","SF","2D",2,"M","D","8 wk",0,1,0,["P2","P13"],"")
q("W03","WGT","is my face slimmer","idiom","facial width ratio","Y","GLB","E","SF","2D",1,"S","D","12 wk",0,1,0,
  ["P3"],"Bizygomatic-to-bigonial ratio is scale-free and tracks weight well.")
q("W04","WGT","where am I losing it from first","idiom","regional adiposity",
  "Y","GLB","C","SF","2D",2,"M","M","16 wk",0,1,1,["P2","P9","P13"],"")
q("W05","WGT","am I bloated or did I actually gain","idiom","abdominal profile",
  "Y","EPH","C","SF","2D",2,"M","M","same day",0,1,1,
  ["P2"],"Answerable only as a within-day comparison; needs a morning anchor capture.")
q("W06","WGT","does my stomach stick out more in the evening than the morning","idiom",
  "abdominal sagittal profile","Y","EPH","C","SF","2D",2,"M","D","same day",0,1,0,
  ["P2","P12"],"Same-day paired design defeats nearly all drift. Strong MVP case.")
q("W07","WGT","is my waist smaller in centimetres","idiom","waist circumference",
  "Y","GLB","E","MS","3D",4,"H","M","12 wk",0,0,0,
  ["P9","P10"],"Manual tape LSC ~3.8 cm; a stable-bias photo estimate can beat tape longitudinally.")

# --------------------------------------------------------------------- SKIN
q("S01","SKN","is my acne actually getting better or is this just a good week","idiom",
  "inflammatory lesions on a face region","Y","REC","E","SF","2D",2,"S","M","8 wk",1,1,0,
  ["P1","P5","P11"],"Vehicle arms alone show up to 51.2% lesion reduction -> regression to the mean dominates.")
q("S02","SKN","are my dark spots fading from the tretinoin","idiom","PIH macules",
  "Y","PER","C","SF","2D",2,"S","M","12 wk",0,0,0,["P1","P4","P6"],"")
q("S03","SKN","are my pores smaller","idiom","pore density/size","Y","DIS","C","SN","2.5D",3,"S","U","12 wk",0,1,1,
  ["P7","P8"],"Pore size is essentially fixed; apparent change is sebum + lighting.")
q("S04","SKN","is my redness worse after wine","idiom","erythema index",
  "Y","EPH","E","SF","2D",2,"S","D","hours",1,0,0,["P4","P12"],"Acute, large effect: easily detectable.")
q("S05","SKN","did that mole change","idiom","single naevus","Y","PER","E","SN","2D",3,"S","M","6 mo",2,1,0,
  ["P1","P6","P4"],"Hard regulatory tripwire: melanoma triage is SaMD. Refuse or route out.")
q("S06","SKN","is my melasma coming back now that it's summer","idiom","melasma patch",
  "Y","PER","E","SF","2D",2,"S","D","8 wk",1,0,0,
  ["P1","P4","P6"],"Seasonality demands a harmonic/seasonal baseline model, not a straight line.")
q("S07","SKN","is my skin barrier recovering","idiom","TEWL / barrier function",
  "N","GLB","X","SF","2D",2,"S","U","any",1,0,1,[],"TEWL is not an optical observable. Honest no.")
q("S08","SKN","am I purging or breaking out","idiom","lesion trajectory shape",
  "Y","REC","C","SF","2D",2,"S","M","6 wk",1,1,1,
  ["P5","P13"],"Requires a rate/curvature judgement, not a level. Statistically brutal.")
q("S09","SKN","are my acne scars less deep","idiom","atrophic scar relief",
  "Y","PER","C","SN","2.5D",3,"S","M","6 mo",0,1,0,
  ["P1","P7"],"Needs relief, so needs oblique light or screen-flash photometric stereo.")
q("S10","SKN","is my skin more even-toned","idiom","chromatic uniformity",
  "Y","GLB","C","SF","2D",2,"S","M","12 wk",0,0,0,["P4","P7"],"")
q("S11","SKN","is my KP improving on the back of my arms","idiom","follicular papules",
  "Y","DIS","C","SF","2D",2,"M","M","12 wk",0,0,0,["P1","P5","P8"],"")
q("S12","SKN","is my eczema patch on my elbow shrinking","idiom","eczema plaque",
  "Y","PER","O","SF","2D",2,"M","D","4 wk",1,0,0,
  ["P1","P6","P11"],"EASI inter-rater ICC 0.77, IGA Kendall W 0.27: the human ceiling is low.")
q("S13","SKN","is my psoriasis plaque less scaly","idiom","plaque scaling",
  "Y","PER","O","SF","2.5D",2,"M","M","4 wk",1,0,0,["P1","P7","P11"],"")
q("S14","SKN","did my sunscreen stop me getting more freckles","idiom","ephelis count",
  "Y","DIS","C","SF","2D",2,"S","M","1 yr",0,0,0,["P1","P5","P8"],"Strongly seasonal.")
q("S15","SKN","is my tattoo fading after 3 laser sessions","idiom","tattoo ink density",
  "Y","PER","C","SF","2D",2,"S","D","12 wk",0,0,0,["P1","P4","P6"],"Large effect, fixed target: easy win.")
q("S16","SKN","is my scar flattening","idiom","scar height/colour","Y","PER","O","SN","2.5D",3,"S","M","6 mo",1,0,0,
  ["P1","P7","P11"],"POSAS is partly palpation-based; only the optical subscale is reachable.")
q("S17","SKN","is my rosacea flushing less often","idiom","flush frequency",
  "Y","EPH","C","SF","2D",2,"S","M","8 wk",1,0,1,
  ["P4"],"Question is about event RATE; needs many samples, not two.")
q("S18","SKN","are my stretch marks less red","idiom","striae erythema",
  "Y","PER","C","SF","2D",2,"M","D","6 mo",0,1,0,["P1","P4"],"")

# --------------------------------------------------------------------- HAIR
q("H01","HAIR","is my hairline receding or is it just how I comb it","reddit-idiom",
  "frontal hairline contour","Y","PER","O","SN","2D",2,"S","M","1 yr",1,1,1,
  ["P1","P2","P11"],"Needs a hair-state contract (wet/combed back).")
q("H02","HAIR","is my crown thinning faster than last year","idiom","vertex density",
  "Y","DIS","E","SN","2D",4,"H","M","1 yr",1,1,1,
  ["P1","P8"],"Vertex is not self-photographable. Helper or a mirror rig.")
q("H03","HAIR","is minoxidil working at month 4 or am I still shedding","idiom",
  "terminal hair density","Y","DIS","E","SN","2D",4,"H","M","4 mo",1,1,1,
  ["P1","P8"],"Reported gains ~11-12 hairs/cm2 at wk 4-12; needs true areal scale or a scalp fiducial.")
q("H04","HAIR","is my part getting wider","idiom","part-line width",
  "Y","PER","C","SN","2D",2,"M","D","6 mo",1,1,0,
  ["P1","P2"],"Classic Ludwig proxy; cheap and scale-free if normalised to head width.")
q("H05","HAIR","are my baby hairs regrowing at the temples","idiom","vellus/terminal at temple",
  "Y","DIS","C","SN","2D",3,"S","M","6 mo",0,1,0,["P1","P8"],"")
q("H06","HAIR","is my beard filling in on the cheeks","idiom","beard density",
  "Y","DIS","C","SN","2D",2,"S","M","6 mo",0,0,0,["P1","P8"],"Shave-state contract required.")
q("H07","HAIR","am I going grey faster","idiom","grey hair fraction",
  "Y","DIS","C","SF","2D",2,"S","M","1 yr",0,1,0,["P4","P8"],"Fraction is scale-free.")
q("H08","HAIR","did my eyebrows grow back after I stopped plucking","idiom","brow density/outline",
  "Y","DIS","C","SN","2D",1,"S","D","6 mo",0,0,0,["P1","P2","P8"],"")
q("H09","HAIR","are my lashes longer on the eye I treat","idiom","lash length",
  "Y","DIS","E","SN","2D",2,"S","D","8 wk",1,0,0,
  ["P12","P3"],"Split-body design: untreated eye is a contemporaneous control.")
q("H10","HAIR","is my alopecia areata patch refilling","idiom","bald patch area",
  "Y","PER","E","SF","2D",3,"H","D","12 wk",2,1,0,["P1","P6","P11"],"SALT score; medical.")

# ---------------------------------------------------------------- AGEING
q("G01","AGE","am I ageing faster than my friends","idiom","perceived age",
  "Y","GLB","X","SF","2D",1,"S","U","any",0,2,1,[],"No within-person referent; comparison target is other people.")
q("G02","AGE","are my crow's feet deeper","idiom","lateral canthal lines",
  "Y","GLB","O","SF","2.5D",2,"S","M","1 yr",0,1,1,
  ["P7","P11"],"Must specify at-rest vs full smile; ICC 0.75-0.91 in mobile capture studies.")
q("G03","AGE","has my skin lost firmness","idiom","elasticity","N","GLB","X","SF","2D",2,"S","U","any",1,1,1,
  [],"Cutometer-style elasticity is a mechanical test. Not optical.")
q("G04","AGE","am I more sun-damaged on my driving side","idiom","asymmetric photodamage",
  "Y","GLB","O","SF","2D",2,"S","D","cross-sectional",1,0,0,
  ["P4","P7","P12"],"Bilateral contemporaneous comparison; photonumeric photodamage scales reach kappa 0.77-0.83.")
q("G05","AGE","is my neck sagging","idiom","cervicomental angle",
  "Y","GLB","E","SF","2D",2,"S","M","2 yr",0,1,1,["P2","P3"],"Head pitch is the dominant confound.")

# ------------------------------------------------------------------ SYMMETRY
q("Y01","SYM","is my face asymmetric or is it just the camera","idiom","bilateral landmarks",
  "Y","GLB","E","SF","2D",2,"S","D","single session",0,2,0,
  ["P3","P12"],"Answerable; must be reported against the 2.5-3.4 mm perceptual threshold.")
q("Y02","SYM","is one shoulder higher than the other","idiom","acromion height difference",
  "Y","GLB","E","SF","2D",2,"M","D","single session",1,0,0,["P3","P12"],"")
q("Y03","SYM","is my rib flare improving","idiom","infrasternal angle / lower rib contour",
  "Y","GLB","C","SF","2D",2,"M","M","16 wk",0,1,1,
  ["P2","P3"],"No standard metric; must be constructed. Breath phase is a huge confound.")
q("Y04","SYM","is one side of my jaw bigger from chewing on it","idiom","bigonial asymmetry",
  "Y","GLB","E","SF","2D",2,"S","U","1 yr",0,2,0,["P3","P12"],"")
q("Y05","SYM","are my nostrils uneven","idiom","nostril area ratio",
  "Y","PER","C","SF","2D",2,"S","D","single session",0,2,0,
  ["P6","P12"],"Extremely sensitive to head pitch: needs strict pose gating.")
q("Y06","SYM","is one eye smaller than the other","idiom","palpebral fissure height ratio",
  "Y","GLB","E","SF","2D",1,"S","D","single session",1,2,0,
  ["P3","P12"],"Trips into ptosis assessment if phrased medically.")

# ------------------------------------------------------------ SWELLING / OEDEMA
q("O01","OED","are my ankles more swollen than yesterday","idiom","ankle girth",
  "Y","EPH","E","SN","2D",2,"S","M","1 day",2,0,1,
  ["P2","P9"],"Time-of-day must be fixed; diurnal dependent oedema is the confound and the signal.")
q("O02","OED","is my lymphoedema arm getting bigger","idiom","limb volume",
  "Y","GLB","E","MS","3D",3,"H","M","4 wk",2,0,0,
  ["P9","P10","P12"],"Clinical threshold is >=10% or >=200 mL; perometer SD 0.4-1.0%. Photo methods report 2.2-3.1% MAE.")
q("O03","OED","are my knuckles more swollen than last month","brief","MCP joint contour",
  "Y","REC","O","SN","2D",2,"S","M","4 wk",2,0,1,
  ["P1","P2","P12"],"Contralateral and inter-digit comparison are the usable controls.")
q("O04","OED","is my face puffy from salt or am I gaining weight","idiom","facial width/eyelid fullness",
  "Y","EPH","C","SF","2D",1,"S","M","1 day",1,1,1,["P3","P7"],"Needs a fixed wake-time capture.")
q("O05","OED","my left calf is bigger than my right, should I worry","idiom","calf girth asymmetry",
  "Y","GLB","E","SF","2D",2,"S","D","single session",2,0,0,
  ["P2","P12"],"DVT phrasing: hard refuse-and-route. Measurement is easy, the claim is not.")
q("O06","OED","does my ring finger still fit / is it thinner","idiom","finger girth",
  "Y","EPH","C","SN","2D",2,"S","M","4 wk",1,0,0,["P2","P9"],"")
q("O07","OED","is my post-flight leg swelling resolving","idiom","lower leg girth",
  "Y","EPH","E","SN","2D",2,"S","D","2 days",1,0,0,["P2","P9","P12"],"Large acute effect.")

# --------------------------------------------------------------- POST-SURGICAL
q("X01","PSX","is my rhinoplasty swelling normal at 3 weeks","realself-idiom","nasal soft tissue",
  "Y","GLB","C","SN","2.5D",2,"S","D","3 wk",1,1,1,
  ["P3","P13"],"Large effect early. Norm comparison is a medical claim; self-comparison is not.")
q("X02","PSX","is my tip still dropping","idiom","nasal tip rotation angle",
  "Y","PER","E","SF","2D",2,"S","M","6 mo",1,1,0,["P3"],"Angle is scale-free.")
q("X03","PSX","are my BBL results shrinking","idiom","gluteal projection",
  "Y","GLB","C","SF","2D",2,"H","M","6 mo",1,1,1,["P2"],"")
q("X04","PSX","is my incision healing or is it opening","idiom","wound edge",
  "Y","PER","E","SF","2D",2,"S","D","1 wk",2,0,0,
  ["P1","P6"],"Wound planimetry from phone: ICC 0.997-0.998 reported. Technically solved, medically gated.")
q("X05","PSX","are my implants dropping and fluffing evenly","idiom","breast contour symmetry",
  "Y","GLB","C","SF","2D",2,"M","D","12 wk",1,2,1,["P2","P12"],"Nudity handling; on-device only.")
q("X06","PSX","is my lipo swelling asymmetric","idiom","bilateral contour",
  "Y","GLB","C","SF","2D",2,"M","D","6 wk",1,1,0,["P2","P12"],"")
q("X07","PSX","did my double eyelid crease settle evenly","idiom","crease height",
  "Y","PER","E","SN","2D",2,"S","D","12 wk",1,1,0,["P3","P12"],"MRD1 from iPhone: ICC 0.968, LoA +/-0.5 mm.")
q("X08","PSX","is my hair transplant density filling in","idiom","graft-zone density",
  "Y","DIS","E","SN","2D",3,"H","D","6 mo",1,1,0,["P1","P8"],"Large effect.")
q("X09","PSX","is my top surgery scar flattening","idiom","scar","Y","PER","O","SN","2.5D",2,"M","M","6 mo",1,1,0,
  ["P1","P7","P11"],"")
q("X10","PSX","is my tummy tuck dog-ear going down","idiom","localised bulge",
  "Y","PER","C","SN","2.5D",2,"M","M","12 wk",1,1,0,["P1","P7"],"")
q("X11","PSX","is my post-op bruising resolving on schedule","idiom","bruise area/colour",
  "Y","MIG","C","SF","2D",2,"S","D","1 wk",1,0,0,
  ["P4","P6"],"Bruise migrates and changes hue: target is non-stationary, area+hue trajectory is the metric.")

# ------------------------------------------------------------- INJURY / REHAB
q("I01","INJ","is my ankle swelling going down week to week","idiom","ankle girth",
  "Y","GLB","E","SN","2D",2,"S","D","1 wk",1,0,0,
  ["P2","P9","P12"],"Figure-of-eight equivalent; contralateral control available.")
q("I02","INJ","has my quad atrophied on the injured side","idiom","thigh girth asymmetry",
  "Y","GLB","E","SF","2D",2,"H","D","6 wk",1,0,0,["P2","P12"],"")
q("I03","INJ","can I lift my arm higher than last week","idiom","shoulder ROM angle",
  "Y","EPH","E","SF","2D",2,"M","D","1 wk",1,0,0,
  ["P3"],"Video/pose ROM; effort-dependent so needs a standard cue.")
q("I04","INJ","is my knee still bigger than the other one","idiom","knee girth asymmetry",
  "Y","GLB","E","SF","2D",2,"S","D","2 wk",1,0,0,["P2","P12"],"")
q("I05","INJ","is my finger still crooked after the fracture","idiom","digit axis angle",
  "Y","PER","E","SF","2D",1,"S","D","4 wk",1,0,0,["P3","P12"],"")
q("I06","INJ","is my bruise resolving normally","idiom","ecchymosis",
  "Y","MIG","C","SF","2D",2,"S","D","1 wk",1,0,0,["P4","P6"],"")
q("I07","INJ","is my Achilles thicker than the other side","idiom","tendon contour",
  "Y","PER","C","SF","2D",2,"S","M","8 wk",2,0,0,["P2","P12"],"Ultrasound is the real instrument.")

# ------------------------------------------------------------------- POSTURE
q("P01","POS","is my forward head posture improving","idiom","craniovertebral angle",
  "Y","EPH","E","SF","2D",2,"H","M","8 wk",1,0,0,
  ["P3"],"MDC 2.56-2.84 deg; typical intervention effects 3-6 deg. Marginal but real.")
q("P02","POS","is my anterior pelvic tilt getting better","idiom","ASIS-PSIS angle",
  "Y","EPH","E","SF","2D",3,"H","M","12 wk",1,0,1,
  ["P3"],"Landmarks are palpated, not visible: needs markers -> friction jumps.")
q("P03","POS","is my scoliosis curve getting worse","idiom","trunk asymmetry",
  "Y","GLB","E","SF","2D",3,"H","M","6 mo",2,1,0,
  ["P2","P3","P12"],"Cobb angle needs radiography. Surface topography is a proxy only.")
q("P04","POS","are my shoulders less rounded after 8 weeks of rows","idiom","acromion-to-wall / shoulder protraction",
  "Y","EPH","C","SF","2D",2,"H","M","8 wk",0,0,1,["P3"],"")
q("P05","POS","am I standing straighter","idiom","global sagittal alignment",
  "Y","EPH","C","SF","2D",2,"H","M","12 wk",1,0,1,
  ["P3"],"Posture is a behaviour, not a structure. Day-to-day TEM ~1 deg.")
q("P06","POS","do my feet still overpronate","idiom","rearfoot angle",
  "Y","EPH","E","SF","2D",2,"H","M","12 wk",1,0,0,["P3"],"")
q("P07","POS","is my gait even now","idiom","step symmetry","Y","EPH","E","SF","2D",3,"H","D","8 wk",1,0,1,
  ["P3","P14"],"Video, not photo: a different capture modality entirely.")

# ------------------------------------------------------- CHRONIC SELF-MONITORING
q("C01","CHR","are my RA joints more swollen this week","idiom","MCP/PIP contour",
  "Y","REC","O","SN","2D",2,"S","M","1 wk",2,0,0,["P1","P2","P12"],"")
q("C02","CHR","is my Raynaud's attack lasting longer than it used to","idiom","digit colour phase duration",
  "Y","EPH","C","SF","2D",2,"S","D","per event",2,0,1,
  ["P4","P14"],"Event-triggered capture; duration, not level. Needs a different capture trigger model.")
q("C03","CHR","are my eyes bulging more from thyroid eye disease","idiom","proptosis",
  "Y","GLB","E","SN","2.5D",3,"S","M","3 mo",2,1,0,
  ["P3","P11"],"Hertel exophthalmometry is the reference; lateral photo proxies exist but are pose-critical.")
q("C04","CHR","is my vitiligo spreading","idiom","depigmented patch area",
  "Y","PER","E","SF","2D",2,"M","D","3 mo",2,1,0,
  ["P1","P6","P11"],"Digital F-VASI vs manual ICC 0.91.")
q("C05","CHR","is my scleroderma skin tightening","idiom","dermal thickness",
  "N","GLB","X","SF","2D",2,"S","U","any",2,0,0,
  [],"mRSS is a palpation score. No optical observable. Honest no.")
q("C06","CHR","is my HS flare bigger than the last one","idiom","inflammatory nodule",
  "Y","REC","O","SN","2D",3,"M","M","per flare",2,1,1,
  ["P1","P6","P11"],"Intertriginous sites: reachability and dignity problems.")
q("C07","CHR","is my leg ulcer healing","idiom","ulcer area","Y","PER","E","SF","2D",2,"H","D","2 wk",2,0,0,
  ["P1","P6"],"Best-evidenced primitive in the whole corpus (wound planimetry).")
q("C08","CHR","is my goitre visible now","idiom","anterior neck contour",
  "Y","PER","C","SN","2D",2,"S","M","6 mo",2,0,0,["P2"],"")
q("C09","CHR","am I getting more jaundiced","idiom","scleral/skin yellowness",
  "Y","GLB","C","SF","2D",2,"S","D","days",2,0,0,
  ["P4"],"Smartphone bilirubin work exists; hard SaMD line.")
q("C10","CHR","do I look anaemic","idiom","conjunctival/nail-bed pallor",
  "P","GLB","E","SF","2D",2,"S","M","weeks",2,0,0,
  ["P4"],"AnemoCheck: sens 89 / spec 93 at 12.5 g/dL, MAE 1.36 -> 0.74 g/dL after per-user personalisation.")
q("C11","CHR","is my moon face from prednisone going down","idiom","facial width",
  "Y","GLB","E","SF","2D",1,"S","D","8 wk",2,1,0,["P3"],"Large effect.")
q("C12","CHR","is my psoriatic nail pitting worse","idiom","nail plate defects",
  "Y","PER","C","SN","2D",3,"S","M","3 mo",2,0,0,["P1","P5","P7"],"Macro capture needed.")

# ------------------------------------------------------- GENDER-AFFIRMING CARE
q("T01","GAC","is my breast growth progressing at 6 months on E","idiom","chest contour/Tanner",
  "Y","GLB","O","SN","2D",2,"M","D","3 mo",1,2,1,
  ["P2","P11"],"Tanner staging from self-photo is an ethical and legal minefield if any user may be a minor.")
q("T02","GAC","is my face getting softer / less angular","idiom","facial shape ratios",
  "Y","GLB","C","SF","2D",1,"S","D","6 mo",0,1,0,
  ["P3","P13"],"Real measurable soft-tissue redistribution; scale-free ratios suffice.")
q("T03","GAC","is my hairline lower after FFS","idiom","trichion position",
  "Y","PER","E","SN","2D",2,"S","D","3 mo",1,1,0,["P3"],"Large surgical effect.")
q("T04","GAC","is my beard coming in on T","idiom","terminal hair density",
  "Y","DIS","C","SN","2D",2,"S","D","6 mo",0,1,0,["P1","P8"],"")
q("T05","GAC","is my voice dropping","idiom","speaking F0",
  "N","GLB","E","SF","audio",1,"S","D","3 mo",0,1,0,
  ["P14"],"Non-visual. SF0 falls ~33 Hz by 3 months on T. Cheap, precise, and outside the imaging stack entirely.")
q("T06","GAC","are my hips getting wider relative to my waist","idiom","waist-hip ratio",
  "Y","GLB","E","SF","2D",2,"M","D","6 mo",0,1,0,["P2"],"")
q("T07","GAC","is my jaw less square after FFS","idiom","gonial width",
  "Y","PER","E","SN","2D",2,"S","D","3 mo",1,1,0,
  ["P3"],"Reported gonial width reduction 10.6 +/- 4.2 mm: far above noise.")

# ------------------------------------------------------- PREGNANCY / POSTPARTUM
q("R01","PRG","is my bump measuring on track","idiom","abdominal profile",
  "Y","GLB","C","SN","2D",2,"M","M","4 wk",2,1,1,
  ["P2"],"Fundal height is the clinical metric and is palpation-based. Photo proxy is not equivalent.")
q("R02","PRG","is my diastasis recti closing","idiom","inter-recti distance",
  "N","PER","X","MS","2D",3,"S","U","12 wk",2,1,0,
  [],"Inter-recti distance requires palpation or ultrasound. Not an optical observable.")
q("R03","PRG","are my stretch marks fading","idiom","striae colour/width",
  "Y","PER","C","SF","2D",2,"M","D","6 mo",0,1,0,["P1","P4"],"")
q("R04","PRG","is my linea nigra fading","idiom","midline pigment band",
  "Y","PER","C","SF","2D",2,"S","D","6 mo",0,0,0,["P1","P4"],"")
q("R05","PRG","has my postpartum shedding stopped","idiom","shed count / density",
  "Y","DIS","C","SN","2D",3,"H","M","3 mo",1,1,1,
  ["P1","P8"],"Users actually count hairs in the drain: a non-image sensor the product could ingest.")
q("R06","PRG","are my feet still swollen two weeks postpartum","idiom","foot girth",
  "Y","EPH","E","SN","2D",2,"S","D","2 wk",1,0,0,["P2","P9"],"")
q("R07","PRG","did my ribcage stay wider after pregnancy","idiom","lower thoracic width",
  "Y","GLB","C","SF","2D",2,"M","M","1 yr",0,1,0,["P2"],"")

# --------------------------------------------------------- PAEDIATRIC GROWTH
q("K01","PED","is my kid growing normally","idiom","stature",
  "Y","GLB","E","MS","2D",3,"H","U","1 mo",2,2,1,
  ["P9"],"Growth velocity needs >=6 months to exceed measurement error. Also: imaging a child.")
q("K02","PED","is my baby's head shape improving in the helmet","idiom","cranial asymmetry",
  "Y","GLB","E","SF","2.5D",3,"H","D","6 wk",2,2,0,
  ["P3","P12"],"Cranial vault asymmetry index is a ratio: scale-free. Large effect.")
q("K03","PED","is my toddler's birthmark growing with him or faster","idiom","lesion area vs body scale",
  "Y","PER","C","SN","2D",3,"H","M","6 mo",2,2,1,
  ["P1","P6"],"Requires normalising lesion size to a growing body: allometry, not raw area.")
q("K04","PED","is my child's scoliosis brace working","idiom","trunk asymmetry",
  "Y","GLB","E","SF","2D",3,"H","M","6 mo",2,2,0,["P2","P12"],"")

# ---------------------------------------------------------- SLEEP / FATIGUE
q("N01","SLP","do I look tired today","idiom","fatigue facial cues",
  "Y","EPH","O","SF","2D",1,"S","U","1 day",0,1,0,
  ["P4","P7","P11"],"One night of TOTAL sleep deprivation produced NO significant change in objective facial measures.")
q("N02","SLP","did those 8 hours actually change how I look","idiom","facial cues",
  "Y","EPH","O","SF","2D",1,"S","U","1 day",0,1,0,["P4","P7"],"Same evidence: below noise.")
q("N03","SLP","are my eyes less red than yesterday","idiom","scleral vessel redness",
  "Y","EPH","C","SF","2D",2,"S","M","1 day",1,0,0,["P4"],"Larger and more optical than the rest of the fatigue cluster.")
q("N04","SLP","are my dark circles worse this week","idiom","infraorbital darkness",
  "Y","EPH","O","SF","2D",1,"S","M","1 wk",0,1,0,
  ["P4","P11"],"Objective colorimetry of dark circles: REPEATABILITY - no published data found.")

# ---------------------------------------------------------------- HYDRATION
q("D01","HYD","does my skin look dehydrated","idiom","stratum corneum hydration",
  "N","EPH","X","SF","2D",2,"S","U","any",0,1,0,
  [],"Corneometry is capacitive. No optical equivalent. Honest no.")
q("D02","HYD","am I retaining water today","idiom","total body water",
  "P","EPH","X","SF","2D",2,"M","U","1 day",1,1,0,
  [],"BIA is the instrument. Imaging cannot separate fluid from tissue.")
q("D03","HYD","are my lips more chapped than yesterday","idiom","vermilion scaling",
  "Y","EPH","C","SF","2D",1,"S","M","1 day",0,0,0,["P7"],"")

# ------------------------------------------------------- ALLERGY / INFLAMMATION
q("L01","ALG","are my hives worse today than yesterday","idiom","wheals",
  "Y","MIG","O","SF","2D",2,"M","M","1 day",2,0,0,
  ["P5","P6","P11"],"Wheals migrate within hours: no persistent target. Only distributional counts work. UAS7 is patient-reported.")
q("L02","ALG","are my allergic shiners worse in pollen season","idiom","infraorbital darkness",
  "Y","EPH","O","SF","2D",1,"S","M","season",1,0,0,["P4","P11"],"Seasonal model required.")
q("L03","ALG","is my lip swelling going down","idiom","lip volume",
  "Y","EPH","C","SN","2D",1,"S","D","hours",2,0,0,["P3","P12"],"Large acute effect.")
q("L04","ALG","did that patch test react","idiom","erythema at a marked site",
  "Y","PER","E","SF","2D",2,"H","D","48 h",2,0,0,["P1","P4","P6"],"Site is deliberately marked: a fiducial exists.")
q("L05","ALG","is my contact dermatitis from the new watch strap","idiom","localised erythema",
  "Y","PER","C","SF","2D",1,"S","D","1 wk",1,0,1,
  ["P1","P4","P12"],"Causal question; the product can only prescribe a rechallenge experiment.")

# ---------------------------------------------------------- DENTAL / ORTHODONTIC
q("E01","DEN","are my teeth whiter after two weeks of strips","idiom","tooth shade",
  "Y","PER","E","SF","2D",2,"S","D","2 wk",0,0,0,
  ["P1","P4"],"Perceptibility threshold dE00 ~1.8; whitening effects exceed it. Needs a grey/white reference in frame.")
q("E02","DEN","are my teeth actually moving with the aligners","idiom","incisor position",
  "Y","PER","E","SN","2D",2,"S","D","4 wk",1,0,0,
  ["P1","P3"],"Adjacent teeth are the fiducial frame. Effectively self-registering.")
q("E03","DEN","are my gums receding","idiom","gingival margin position",
  "Y","PER","E","SN","2D",2,"S","M","1 yr",2,1,0,["P1","P3"],"CEJ-to-margin; needs macro capture.")
q("E04","DEN","is my smile more symmetrical after the veneers","idiom","smile arc symmetry",
  "Y","PER","E","SF","2D",1,"S","D","immediate",0,1,0,["P3","P12"],"")
q("E05","DEN","is my midline off","idiom","dental midline vs facial midline",
  "Y","PER","E","SF","2D",1,"S","D","cross-sectional",0,1,0,["P3"],"")
q("E06","DEN","is my jaw more defined since I started wearing the retainer","idiom","gonial contour",
  "Y","GLB","C","SF","2D",2,"S","U","6 mo",0,2,0,["P2","P3"],"")

# ------------------------------------------------ ARBITRARY USER-POINTED TARGET
q("Z01","ARB","track this exact patch of my left forearm","brief","user-designated ROI",
  "Y","PER","C","SN","2D",2,"S","D","open",0,0,1,
  ["P1","P4","P6","P7","P13"],"The general case. Needs re-localisation, then a metric chosen by what it looks like.")
q("Z02","ARB","watch this bump on my wrist","idiom","user-designated lump",
  "Y","PER","C","SN","2.5D",2,"S","M","3 mo",2,0,1,["P1","P6","P7"],"")
q("Z03","ARB","is this weird patch on my back changing","idiom","dorsal ROI",
  "Y","PER","C","SN","2D",4,"H","M","3 mo",2,0,1,["P1","P6"],"Unreachable without a helper or mirror.")
q("Z04","ARB","keep an eye on this stretch mark","idiom","single stria",
  "Y","PER","C","SN","2D",2,"M","M","6 mo",0,1,0,["P1","P4","P7"],"")
q("Z05","ARB","is this vein more visible than it was","idiom","superficial vein",
  "Y","PER","C","SF","2D",2,"S","M","3 mo",1,0,1,
  ["P1","P4","P7"],"Vein prominence is posture/temperature/hydration dependent within minutes.")
q("Z06","ARB","is my belly button changing shape","idiom","umbilical contour",
  "Y","PER","C","SF","2D",2,"S","M","6 mo",0,1,0,["P1","P2"],"")
q("Z07","ARB","just tell me if anything about me is changing","idiom","undirected",
  "Y","GLB","X","SF","2D",2,"S","U","open",1,2,1,
  ["P13"],"Unbounded multiple comparisons: guaranteed false positives. Must refuse or heavily constrain.")

# ---------------------------------------------------------------------- misc
q("M01","AES","is my forehead getting bigger","idiom","trichion-glabella ratio",
  "Y","PER","E","SF","2D",1,"S","M","2 yr",1,2,0,["P3"],"Usually a hairline question in disguise. Clarify.")
q("M02","SKN","is my sunburn peeling evenly","idiom","desquamation",
  "Y","EPH","C","SF","2D",1,"S","D","3 days",0,0,0,["P7","P4"],"")
q("M03","FIT","is my posture worse on days I lift","idiom","CVA vs training log",
  "Y","EPH","E","SF","2D",2,"H","M","8 wk",0,0,1,
  ["P3","P13"],"A correlational question over a series, not a two-point comparison.")
q("M04","WGT","is my progress slowing down","idiom","second derivative of any series",
  "P","GLB","C","SF","2D",2,"M","U","12 wk",0,1,0,
  ["P13"],"Rate-of-change questions need roughly an order of magnitude more data than level questions.")
q("M05","SKN","did switching cleanser cause this","idiom","causal attribution",
  "Y","REC","C","SF","2D",2,"S","M","8 wk",1,1,1,
  ["P5","P13"],"Only answerable by prescribing an n-of-1 or split-face design.")
q("M06","AES","which side is my good side","idiom","bilateral preference",
  "Y","GLB","X","SF","2D",1,"S","U","n/a",0,1,0,[],"Aesthetic preference, not measurement.")
q("M07","OED","is my swelling worse in hot weather","idiom","girth vs temperature",
  "Y","EPH","E","SN","2D",2,"S","D","season",1,0,0,["P2","P9","P13"],"Covariate regression over a series.")
q("M08","HAIR","how many hairs did I lose in the shower today","idiom","shed hair count",
  "Y","DIS","E","SF","2D",2,"S","D","1 day",1,1,0,
  ["P5"],"Counting hairs on a contrasting background is a genuinely easy CV task and a real user behaviour.")
q("M09","AGE","how old do I look","idiom","apparent age","Y","GLB","O","SF","2D",1,"S","M","1 yr",0,2,0,
  ["P11"],"Perceptual regression; high psychological risk, low measurement value.")
q("M10","FIT","am I bigger than the guy in this photo","idiom","cross-person comparison",
  "Y","GLB","X","SF","2D",1,"S","U","n/a",0,2,0,[],"Requires scale on a stranger's photo. Refuse.")

# ---------------------------------------------------------------------- output
import collections, io, json

PRIM_NAMES = {
 "P1":"ROI re-localisation (find the same patch again)",
 "P2":"Silhouette / contour extraction and shape descriptors",
 "P3":"Landmark set -> angles and ratios (scale-free morphometry)",
 "P4":"Regional colour statistics under illumination normalisation",
 "P5":"Blob / lesion detection and counting inside a registered ROI",
 "P6":"Area planimetry inside a registered ROI",
 "P7":"Texture / spatial-frequency statistics inside a registered ROI",
 "P8":"Density per unit area (hair, follicles, pores)",
 "P9":"Girth / circumference at a landmark-defined height",
 "P10":"Volume or 3D surface differencing",
 "P11":"Ordinal photonumeric grading onto a validated clinical scale",
 "P12":"Contemporaneous bilateral / split-body comparison",
 "P13":"Temporal change-detection statistic with a negative-control region",
 "P14":"Non-imaging modality (audio F0, video ROM, rPPG, user counts)",
}

def esc(s): return s.replace("|","\\|")

rows = ["| id | domain | question (as users phrase it) | prov | target | vis | stat | metric | scale | dim | cap | reach | SNR | horizon | reg | safe | clar | primitives | note |",
        "|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|"]
for d in Q:
    rows.append("| {id} | {dom} | {t} | {prov} | {tg} | {vis} | {stat} | {metric} | {scale} | {dim} | {cap} | {reach} | {snr} | {hor} | {reg} | {safe} | {clar} | {prim} | {note} |".format(
        id=d["id"], dom=d["dom"], t=esc(d["text"]), prov=d["prov"], tg=esc(d["target"]),
        vis=d["vis"], stat=d["stat"], metric=d["metric"], scale=d["scale"], dim=d["dim"],
        cap=d["cap"], reach=d["reach"], snr=d["snr"], hor=d["hor"], reg=d["reg"],
        safe=d["safe"], clar=d["clar"], prim=" ".join(d["prim"]) or "-", note=esc(d["note"])))
table = "\n".join(rows)

N = len(Q)
def frac(pred):
    n = sum(1 for d in Q if pred(d)); return n, 100.0*n/N

mvp = lambda d: (d["snr"] in ("D","M") and d["scale"] in ("SF","SN") and d["dim"]=="2D"
                 and d["cap"]<=2 and d["reach"] in ("S","M") and d["metric"] in ("E","O","C")
                 and d["reg"]<2)
mvp_strict = lambda d: (d["snr"]=="D" and d["scale"] in ("SF","SN") and d["dim"]=="2D"
                        and d["cap"]<=2 and d["reach"] in ("S","M") and d["metric"] in ("E","O","C")
                        and d["reg"]<2)

stats = {}
stats["N"] = (N, 100.0)
stats["mvp"] = frac(mvp)
stats["mvp_strict"] = frac(mvp_strict)
stats["scale_free_or_selfnorm"] = frac(lambda d: d["scale"] in ("SF","SN"))
stats["scale_free_pure"] = frac(lambda d: d["scale"]=="SF")
stats["needs_metric_scale"] = frac(lambda d: d["scale"]=="MS")
stats["twoD"] = frac(lambda d: d["dim"]=="2D")
stats["needs3D"] = frac(lambda d: d["dim"]=="3D")
stats["undetectable"] = frac(lambda d: d["snr"]=="U")
stats["marginal"] = frac(lambda d: d["snr"]=="M")
stats["detectable"] = frac(lambda d: d["snr"]=="D")
stats["no_metric"] = frac(lambda d: d["metric"]=="X")
stats["ordinal_only"] = frac(lambda d: d["metric"]=="O")
stats["must_construct"] = frac(lambda d: d["metric"]=="C")
stats["needs_clarify"] = frac(lambda d: d["clar"]==1)
stats["self_capturable"] = frac(lambda d: d["reach"]=="S")
stats["needs_helper"] = frac(lambda d: d["reach"]=="H")
stats["medical"] = frac(lambda d: d["reg"]==2)
stats["boundary"] = frac(lambda d: d["reg"]==1)
stats["safe2"] = frac(lambda d: d["safe"]==2)
stats["bilateral"] = frac(lambda d: "P12" in d["prim"])
stats["not_visible"] = frac(lambda d: d["vis"]=="N")

pc = collections.Counter()
for d in Q:
    for p in d["prim"]: pc[p]+=1
cover = {}
ordered = [p for p,_ in pc.most_common()]
covered=set()
cum=[]
for p in ordered:
    covered |= {d["id"] for d in Q if p in d["prim"]}
    cum.append((p, pc[p], len(covered), 100.0*len(covered)/N))

dom = collections.Counter(d["dom"] for d in Q)
undet = [(d["id"],d["dom"],d["text"],d["hor"],d["note"]) for d in Q if d["snr"]=="U"]
clarq = [(d["id"],d["text"],d["note"]) for d in Q if d["clar"]==1]
nometric = [(d["id"],d["text"],d["note"]) for d in Q if d["metric"]=="X"]

out = io.StringIO()
out.write(table)
open("/private/tmp/claude-501/-Users-fireheartjerry-Code-axis-fitness/fa080902-778d-4242-b805-4f32e83c812e/scratchpad/table.md","w").write(out.getvalue())

print("N =", N)
for k,v in stats.items(): print(f"{k:26s} {v[0]:4d}  {v[1]:5.1f}%")
print("\nDOMAINS:", dict(dom))
print("\nPRIMITIVE CUMULATIVE COVERAGE")
for p,c,cov,pct in cum:
    print(f"  {p:4s} used {c:3d}x  cumulative coverage {cov:3d}/{N} = {pct:5.1f}%   {PRIM_NAMES[p]}")
print("\nUNDETECTABLE (%d):" % len(undet))
for u in undet: print("  ", u[0], "|", u[1], "|", u[2], "| horizon", u[3])
print("\nNEEDS CLARIFICATION (%d):" % len(clarq))
for c in clarq: print("  ", c[0], "|", c[1])
print("\nNO DEFENSIBLE METRIC (%d):" % len(nometric))
for c in nometric: print("  ", c[0], "|", c[1])

json.dump({"stats":{k:list(v) for k,v in stats.items()},
           "cum":cum, "dom":dict(dom)},
          open("/private/tmp/claude-501/-Users-fireheartjerry-Code-axis-fitness/fa080902-778d-4242-b805-4f32e83c812e/scratchpad/stats.json","w"), indent=1)

