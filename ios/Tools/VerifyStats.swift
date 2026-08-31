import Foundation

// Validates Axis/Stats against SciPy 1.13.1.
//
// The expected values below were computed by scipy.stats and scipy.special on
// this machine and pasted in as literals. That is the `port-reference` role
// from brownfield/capabilities/skin/SKIN_ECOSYSTEM_2026.md being used for
// exactly what it is for: SciPy is catalogued ADOPT-reference-REJECT-runtime
// because it can never ship in an iOS binary, but it is the authoritative
// oracle to check a hand-written implementation against.
//
// Regenerate with tools/regen-stats-oracle.py if a function changes.

@main
struct VerifyStats {
    static func main() {
        var failures = 0
        var checks = 0

        func near(
            _ label: String,
            _ actual: Double,
            _ expected: Double,
            tolerance: Double = 1e-9
        ) {
            checks += 1
            let scale = max(1.0, abs(expected))
            let error = abs(actual - expected) / scale
            if error <= tolerance {
                print(String(format: "  ok    %@  %.12g", label, actual))
            } else {
                failures += 1
                print(String(
                    format: "  FAIL  %@  got %.15g expected %.15g (rel %.2e)",
                    label, actual, expected, error))
            }
        }

        print("Distribution functions vs SciPy 1.13.1")
        let cases: [(String, Double, Double)] = [
            ("studentTCDF(0.0,5)", StatsDistribution.studentTCDF(0.0, degreesOfFreedom: 5), 0.5),
            ("studentTCDF(1.0,5)", StatsDistribution.studentTCDF(1.0, degreesOfFreedom: 5), 0.8183912661754387),
            ("studentTCDF(2.5,5)", StatsDistribution.studentTCDF(2.5, degreesOfFreedom: 5), 0.9727549503288119),
            ("studentTCDF(-2.5,5)", StatsDistribution.studentTCDF(-2.5, degreesOfFreedom: 5), 0.027245049671188105),
            ("studentTCDF(1.96,1000)", StatsDistribution.studentTCDF(1.96, degreesOfFreedom: 1000), 0.9748634075221256),
            ("studentTCDF(3.2,12)", StatsDistribution.studentTCDF(3.2, degreesOfFreedom: 12), 0.9961837305995946),
            ("studentTCDF(-0.7,30)", StatsDistribution.studentTCDF(-0.7, degreesOfFreedom: 30), 0.24466022174983582),
            ("studentTCDF(0.5,1)", StatsDistribution.studentTCDF(0.5, degreesOfFreedom: 1), 0.6475836176504333),
            ("studentTQuantile(0.975,5)", StatsDistribution.studentTQuantile(0.975, degreesOfFreedom: 5), 2.570581835636314),
            ("studentTQuantile(0.975,30)", StatsDistribution.studentTQuantile(0.975, degreesOfFreedom: 30), 2.0422724563012373),
            ("studentTQuantile(0.95,12)", StatsDistribution.studentTQuantile(0.95, degreesOfFreedom: 12), 1.7822875556491589),
            ("studentTQuantile(0.005,8)", StatsDistribution.studentTQuantile(0.005, degreesOfFreedom: 8), -3.3553873313333966),
            ("studentTQuantile(0.5,7)", StatsDistribution.studentTQuantile(0.5, degreesOfFreedom: 7), 6.878509567092043e-17),
            ("studentTQuantile(0.99,1)", StatsDistribution.studentTQuantile(0.99, degreesOfFreedom: 1), 31.82051595375758),
            ("studentTQuantile(0.975,120)", StatsDistribution.studentTQuantile(0.975, degreesOfFreedom: 120), 1.9799304050527766),
            ("fCDF(1.0,3,10)", StatsDistribution.fCDF(1.0, 3, 10), 0.5676627969783027),
            ("fCDF(2.5,4,20)", StatsDistribution.fCDF(2.5, 4, 20), 0.9248533703647253),
            ("fCDF(0.5,1,1)", StatsDistribution.fCDF(0.5, 1, 1), 0.39182655203060734),
            ("fCDF(5.0,10,5)", StatsDistribution.fCDF(5.0, 10, 5), 0.9551917702464295),
            ("fCDF(1.2,29,58)", StatsDistribution.fCDF(1.2, 29, 58), 0.7273091150176261),
            ("fCDF(3.33,2,100)", StatsDistribution.fCDF(3.33, 2, 100), 0.9601965210305127),
            ("fQuantile(0.975,3,10)", StatsDistribution.fQuantile(0.975, 3, 10), 4.825621493405406),
            ("fQuantile(0.025,4,20)", StatsDistribution.fQuantile(0.025, 4, 20), 0.11682320526524603),
            ("fQuantile(0.95,29,58)", StatsDistribution.fQuantile(0.95, 29, 58), 1.6629007806443885),
            ("fQuantile(0.975,9,18)", StatsDistribution.fQuantile(0.975, 9, 18), 2.929112493123265),
            ("fQuantile(0.5,2,2)", StatsDistribution.fQuantile(0.5, 2, 2), 1.0),
            ("normalCDF(0.0)", StatsDistribution.normalCDF(0.0), 0.5),
            ("normalCDF(1.0)", StatsDistribution.normalCDF(1.0), 0.8413447460685429),
            ("normalCDF(-1.0)", StatsDistribution.normalCDF(-1.0), 0.15865525393145707),
            ("normalCDF(1.959963985)", StatsDistribution.normalCDF(1.959963985), 0.9750000000268816),
            ("normalCDF(2.5)", StatsDistribution.normalCDF(2.5), 0.9937903346742238),
            ("normalCDF(-3.0)", StatsDistribution.normalCDF(-3.0), 0.001349898031630093),
            ("normalQuantile(0.975)", StatsDistribution.normalQuantile(0.975), 1.959963984540054),
            ("normalQuantile(0.025)", StatsDistribution.normalQuantile(0.025), -1.9599639845400545),
            ("normalQuantile(0.5)", StatsDistribution.normalQuantile(0.5), 0.0),
            ("normalQuantile(0.99)", StatsDistribution.normalQuantile(0.99), 2.3263478740408408),
            ("normalQuantile(0.001)", StatsDistribution.normalQuantile(0.001), -3.090232306167813),
            ("chiSquaredCDF(3.84,1)", StatsDistribution.chiSquaredCDF(3.84, degreesOfFreedom: 1), 0.949956478751295),
            ("chiSquaredCDF(10.0,5)", StatsDistribution.chiSquaredCDF(10.0, degreesOfFreedom: 5), 0.9247647538534879),
            ("chiSquaredCDF(1.0,3)", StatsDistribution.chiSquaredCDF(1.0, degreesOfFreedom: 3), 0.19874804309879915),
            ("chiSquaredCDF(25.0,20)", StatsDistribution.chiSquaredCDF(25.0, degreesOfFreedom: 20), 0.7985688950544642),
            ("chiSquaredQuantile(0.95,1)", StatsDistribution.chiSquaredQuantile(0.95, degreesOfFreedom: 1), 3.8414588206941205),
            ("chiSquaredQuantile(0.95,10)", StatsDistribution.chiSquaredQuantile(0.95, degreesOfFreedom: 10), 18.307038053275146),
            ("chiSquaredQuantile(0.025,7)", StatsDistribution.chiSquaredQuantile(0.025, degreesOfFreedom: 7), 1.6898691806773551),
            ("incompleteBeta(0.5,2,3)", StatsDistribution.incompleteBeta(0.5, 2, 3), 0.6875),
            ("incompleteBeta(0.1,0.5,0.5)", StatsDistribution.incompleteBeta(0.1, 0.5, 0.5), 0.20483276469913345),
            ("incompleteBeta(0.9,5,1)", StatsDistribution.incompleteBeta(0.9, 5, 1), 0.5904900000000001),
            ("incompleteBeta(0.3,10,20)", StatsDistribution.incompleteBeta(0.3, 10, 20), 0.3640040810719437),
            ("incompleteBeta(0.99,1,1)", StatsDistribution.incompleteBeta(0.99, 1, 1), 0.99),
            ("logGamma(1.0)", StatsDistribution.logGamma(1.0), 0.0),
            ("logGamma(2.5)", StatsDistribution.logGamma(2.5), 0.2846828704729192),
            ("logGamma(10.0)", StatsDistribution.logGamma(10.0), 12.801827480081469),
            ("logGamma(0.5)", StatsDistribution.logGamma(0.5), 0.5723649429247),
            ("logGamma(100.0)", StatsDistribution.logGamma(100.0), 359.1342053695754),
        ]
        for (label, actual, expected) in cases {
            // Quantiles are found by bisection to 1e-12 of the bracket, so they
            // are held to a looser tolerance than the CDFs they invert.
            let tolerance = label.contains("Quantile") ? 1e-7 : 1e-9
            near(label, actual, expected, tolerance: tolerance)
        }


        // MARK: - Intraclass correlation
        //
        // Reference values come from an independent transcription of Shrout &
        // Fleiss (1979) Table 4 and McGraw & Wong (1996) as reproduced in
        // Koo & Li (2016) Table 3 -- written from the formulas rather than
        // ported from this Swift, so agreement means something.
        //
        // dataSF is Shrout & Fleiss's own worked example (6 targets, 4 judges),
        // whose published answers are ICC(1,1)=0.17, ICC(2,1)=0.29 and
        // ICC(3,1)=0.71. That anchors the oracle itself.

        print("")
        print("ICC vs an independent implementation")

        let dataSF: [[Double]] = [
            [9.0, 2.0, 5.0, 8.0],
            [6.0, 1.0, 3.0, 2.0],
            [8.0, 4.0, 6.0, 8.0],
            [7.0, 1.0, 2.0, 6.0],
            [10.0, 5.0, 6.0, 9.0],
            [6.0, 2.0, 4.0, 7.0],
        ]
        let dataHI: [[Double]] = [
            [50.39224075190453, 50.5030563650878, 51.89223086096105, 49.30468531733965, 49.025860271262516],
            [37.9975598624067, 42.20526178143483, 41.050716771439475, 42.08265476881968, 38.300483849856285],
            [47.94361244726202, 45.61426252638358, 45.80367658774457, 44.316001759076194, 46.34394033423498],
            [44.76453631583812, 42.952804187501634, 44.28939744746924, 41.84729238988064, 41.3094963161364],
            [43.085773788146696, 43.431787339497504, 44.69655666251861, 44.02726712895166, 43.85423824829623],
            [43.82991984113998, 42.9968009906037, 44.604301071598414, 43.38872073191589, 44.66609252098254],
            [55.53347778889656, 54.804611741476194, 57.83940557431946, 56.079620066136236, 56.65659616727125],
            [58.050580719183536, 54.60582508145536, 58.37103968319944, 57.62022461135219, 53.30950883401117],
            [51.56413905966755, 53.452668440455135, 54.75482867090173, 52.55983046795289, 53.441932551893096],
            [20.237796343984833, 18.446432029845823, 19.57736271885094, 21.452548787582085, 21.50770158877453],
            [42.06657625479914, 42.103072437081465, 40.79633175997837, 39.00960374872, 42.23420083931818],
            [50.798858917774865, 51.51339552078959, 52.11221773950803, 53.18471703331546, 52.430186746602],
            [56.130997790095876, 56.35884708517352, 57.18580087700504, 55.89753118095373, 55.07056437242855],
            [63.72666804831155, 65.37170798081016, 65.23237974936427, 63.9480600428257, 62.89002866986727],
            [69.5951688849066, 70.80039037813465, 68.91249794438934, 69.1890293895694, 68.97832236123357],
            [73.25343570277265, 76.5812436733074, 76.94379766599269, 75.98514355990042, 74.13598275634432],
            [57.53117226020722, 50.33043534775807, 55.2434705860262, 54.81427421288196, 53.58035439898609],
            [44.6114762716328, 47.982239998832945, 47.28194206566645, 46.8516493418065, 48.11948703429329],
            [52.6743247962933, 49.620620326367025, 51.968612603729305, 54.239160098677516, 51.70316146706205],
            [53.6135283357941, 54.88365392068872, 54.354059495491406, 54.39756149416065, 53.866058425376934],
            [66.30943359787726, 69.35126340617475, 67.26067391257604, 66.82240526763636, 68.48237278912164],
            [58.709818036693704, 58.06654596753147, 55.912574368375196, 56.927261075882036, 60.14818061154227],
            [44.99011846957965, 41.41544583620195, 41.431744749400856, 39.612768453312654, 41.75871289208746],
            [55.72780152884994, 58.57579756248941, 58.04327787898989, 59.94751833619523, 57.09369771250879],
            [51.63019394691482, 49.231021268745785, 49.7973204492416, 50.31616417267201, 51.513892228471555],
            [72.7587229105572, 72.1545771547796, 75.83408645877488, 71.50405222133658, 70.60409072676784],
            [64.84739823084836, 66.42234164142083, 62.1532146466574, 68.30149727484017, 64.82466229349666],
            [50.052544912325956, 48.8588163526433, 51.8162128221411, 51.07851846614843, 52.90822136893257],
            [53.63041693300753, 53.23953425390053, 52.16252151588458, 53.117801539578615, 51.10154640125853],
            [48.43728405502937, 45.47734754678509, 47.71955977181094, 45.90123955720615, 46.956082407838345],
        ]
        let dataLO: [[Double]] = [
            [29.113357334075907, 52.415523710336835, 44.13915133559688, 47.40077320077414, 35.50504683475201],
            [42.29271256213089, 42.62401072403215, 55.22176536972472, 51.39913829597366, 57.46850036435236],
            [57.05763937475246, 40.75232965858184, 39.821498382180295, 39.69569610242358, 47.20835419209146],
            [51.7889779876376, 71.9407534091408, 44.825108305257594, 42.86325576832424, 44.72368104001414],
            [52.534438026588234, 56.712981981338245, 53.993142745699835, 70.69812476461925, 45.60532322924743],
            [65.0996322239045, 61.20733896316692, 51.62009533892848, 57.91545338010851, 53.949190779084105],
            [48.69745800700967, 41.20522702394524, 46.88773621236701, 46.18784460774584, 36.8083134685959],
            [48.631595864160566, 51.2471213919783, 53.356660184515874, 38.97120217471945, 40.62401859961422],
            [61.09422458649498, 63.714585148689785, 49.627184845563846, 41.2052832822843, 46.44909689673794],
            [42.880998011825895, 55.90866449153819, 41.17020691406994, 47.428432434818724, 41.48616132415955],
            [43.65003921673879, 54.24265917234525, 53.706057198370836, 45.28154073529535, 54.85488332640767],
            [52.61961710394592, 54.44425632142701, 31.169900502355983, 43.553798437157255, 31.247388715662822],
            [62.67757842007939, 49.652410827200775, 54.744863380598005, 54.28212301375368, 30.405450127024736],
            [46.52799737219821, 70.5649953948859, 42.744565732641455, 35.42756043794617, 63.376354594529204],
            [59.48129869005565, 37.874558235888514, 50.526948303536095, 55.212843286821744, 64.37421302107259],
            [38.80082944765397, 52.263781958036816, 65.47524168471799, 48.45068917686198, 46.649590266725326],
            [48.87110327480125, 68.40431382974418, 61.19800644838724, 61.76852845215274, 56.264598688421955],
            [44.88953544134482, 64.19297510018617, 39.88182046074737, 60.76250115965888, 51.83949598590273],
            [39.874089899940124, 50.91676247686991, 53.52662398797652, 61.10932477744752, 41.92540144347925],
            [42.47353206363038, 41.1715952333566, 55.05885882503813, 50.14853725455169, 43.42591960926914],
            [50.37273188072756, 59.577790733124665, 55.96821581767737, 49.5987350597112, 42.742789449520465],
            [52.85037686906375, 47.2105345208106, 36.778781239638526, 57.46581439555023, 31.2696527886363],
            [39.45540191049734, 51.58824363503725, 54.02626389103572, 59.033093222890315, 52.33798476882522],
            [48.254905222634754, 51.96542303987498, 50.73460018113108, 55.73931429667511, 50.634173845088036],
            [71.62131368817788, 51.95454764857981, 54.633232792574766, 46.49325888788012, 29.27130077606571],
            [64.9178368437912, 44.53532559249135, 40.57332901415597, 51.956911834820815, 63.79512074797357],
            [67.9517071754367, 40.378563586526724, 50.51096929836831, 56.605657462925286, 70.99038288542789],
            [51.175276500673206, 49.491375306494454, 37.83208957074807, 44.25654302390906, 38.471208596814684],
            [62.19087242930749, 53.986936405290365, 30.096315940133724, 58.22677528952515, 46.26590619079522],
            [64.04699983940893, 42.333826165622774, 35.14894885747159, 61.186816387247504, 57.47773951354756],
        ]
        let dataOFF: [[Double]] = [
            [44.52528496103778, 46.62712433675776, 50.72863278551499, 52.971642391796436],
            [49.051032454686876, 51.11602834562787, 53.855291275046724, 55.873194513390445],
            [50.35576239368829, 54.428241672432726, 58.75875762175989, 59.7231113946854],
            [51.4658783046189, 52.245356592863224, 55.7498292368708, 59.56998236989145],
            [34.39264079128368, 37.72193844338961, 39.002490747531816, 42.752152994137866],
            [49.6148465332795, 51.573119529381714, 56.39308399185631, 57.52675891398706],
            [51.51296055337136, 51.90874269551927, 56.74713993513396, 58.875852112765415],
            [48.16545679111592, 52.45285890771193, 54.33377897141213, 56.856997153271436],
            [68.03144682699185, 69.6736241828144, 74.60782125113727, 77.14892787102048],
            [56.31626779188109, 59.17374665887031, 62.90737590201697, 63.37289956654754],
            [62.41913634246326, 66.00674420154779, 69.45435530862065, 70.83758944688057],
            [43.59071139862653, 48.17772561634018, 50.26087378700367, 52.52598786377828],
            [45.083797831464295, 49.64088390592356, 52.697172796452605, 55.243125409983364],
            [50.04095254279459, 53.99787140673069, 56.209652782877455, 60.54352263813996],
            [32.06640549326743, 35.63345024516126, 36.3073452474966, 40.466558088794216],
            [43.61758970099534, 49.008629070951436, 53.07507677620596, 53.77449556925754],
            [38.07399263818385, 41.85921425699778, 45.12929608457428, 46.63962516689667],
            [48.49785746328038, 51.782350288212804, 54.34704626603056, 57.640338124413894],
            [51.27456585217074, 53.58004499123001, 58.279816300695614, 59.15695924711172],
            [49.432299943232096, 53.76826488694677, 56.60126898631565, 58.31816131008322],
            [48.03031672778249, 54.401387020055395, 57.149749254994596, 58.46600621215996],
            [51.74222393061768, 53.803736339256716, 56.98429892143488, 60.78800875150295],
            [47.467390807870736, 51.31892357259151, 54.10391189540151, 56.81071457447464],
            [52.06704106060499, 56.883455001307155, 58.73910921045599, 63.22550652655906],
            [55.99150692558392, 60.370115738114464, 62.69806224829304, 66.17825048657434],
        ]

        func form(_ name: String) -> StatsReliability.Form {
            switch name {
            case "oneWaySingle":            return .oneWaySingle
            case "oneWayAverage":           return .oneWayAverage
            case "twoWayAbsoluteSingle":    return .twoWayAbsoluteSingle
            case "twoWayAbsoluteAverage":   return .twoWayAbsoluteAverage
            case "twoWayConsistencySingle": return .twoWayConsistencySingle
            default:                        return .twoWayConsistencyAverage
            }
        }

        let iccCases: [(String, String, [[Double]], Double)] = [
            ("SF ICC(1,1)", "oneWaySingle", dataSF, 0.16574176840547553),
            ("SF ICC(1,k)", "oneWayAverage", dataSF, 0.4427971336792688),
            ("SF ICC(2,1)", "twoWayAbsoluteSingle", dataSF, 0.2897637795275592),
            ("SF ICC(2,k)", "twoWayAbsoluteAverage", dataSF, 0.6200505475989893),
            ("SF ICC(3,1)", "twoWayConsistencySingle", dataSF, 0.7148407148407154),
            ("SF ICC(3,k)", "twoWayConsistencyAverage", dataSF, 0.9093155423770697),
            ("HI ICC(1,1)", "oneWaySingle", dataHI, 0.982861215667008),
            ("HI ICC(1,k)", "oneWayAverage", dataHI, 0.9965245917149483),
            ("HI ICC(2,1)", "twoWayAbsoluteSingle", dataHI, 0.9828608695526174),
            ("HI ICC(2,k)", "twoWayAbsoluteAverage", dataHI, 0.9965245205540505),
            ("HI ICC(3,1)", "twoWayConsistencySingle", dataHI, 0.9827616361594611),
            ("HI ICC(3,k)", "twoWayConsistencyAverage", dataHI, 0.9965041165836724),
            ("LO ICC(1,1)", "oneWaySingle", dataLO, 0.016953921191684825),
            ("LO ICC(1,k)", "oneWayAverage", dataLO, 0.07938599064214134),
            ("LO ICC(2,1)", "twoWayAbsoluteSingle", dataLO, 0.02299153974039707),
            ("LO ICC(2,k)", "twoWayAbsoluteAverage", dataLO, 0.10527588035448374),
            ("LO ICC(3,1)", "twoWayConsistencySingle", dataLO, 0.02371994916147654),
            ("LO ICC(3,k)", "twoWayConsistencyAverage", dataLO, 0.10832216118217305),
            ("OFF ICC(1,1)", "oneWaySingle", dataOFF, 0.7776806794482755),
            ("OFF ICC(1,k)", "oneWayAverage", dataOFF, 0.9332983748797458),
            ("OFF ICC(2,1)", "twoWayAbsoluteSingle", dataOFF, 0.7888617354069054),
            ("OFF ICC(2,k)", "twoWayAbsoluteAverage", dataOFF, 0.9372841464986666),
            ("OFF ICC(3,1)", "twoWayConsistencySingle", dataOFF, 0.9875227878852082),
            ("OFF ICC(3,k)", "twoWayConsistencyAverage", dataOFF, 0.9968512310779969),
        ]
        for (label, formName, values, expected) in iccCases {
            guard let sample = try? StatsSample.RepeatedMeasures(values) else {
                near(label, Double.nan, expected); continue
            }
            let result = StatsReliability.icc(sample, form: form(formName))
            // Swift clamps point estimates to 0...1, so a negative reference is
            // compared against the clamp rather than the raw ratio.
            near(label, result.value, max(0, min(1, expected)), tolerance: 1e-10)
        }

        let ciCases: [(String, String, [[Double]], Double, Double)] = [
            ("SF CI(1,1)", "oneWaySingle", dataSF, -0.13293232487475085, 0.7225600623281211),
            ("SF CI(2,1)", "twoWayAbsoluteSingle", dataSF, 0.018786513374712044, 0.761084369648953),
            ("SF CI(3,1)", "twoWayConsistencySingle", dataSF, 0.34246476503392603, 0.9458582599553597),
            ("HI CI(1,1)", "oneWaySingle", dataHI, 0.9711429215803098, 0.9908541886937242),
            ("HI CI(2,1)", "twoWayAbsoluteSingle", dataHI, 0.9711398032105043, 0.9908544694288265),
            ("HI CI(3,1)", "twoWayConsistencySingle", dataHI, 0.9709056640249254, 0.9908133069385421),
            ("LO CI(1,1)", "oneWaySingle", dataLO, -0.07781797487482467, 0.1733815066323767),
            ("LO CI(2,1)", "twoWayAbsoluteSingle", dataLO, -0.07079537329377308, 0.1778955474562027),
            ("LO CI(3,1)", "twoWayConsistencySingle", dataLO, -0.07340226326285083, 0.18275915759242892),
            ("OFF CI(1,1)", "oneWaySingle", dataOFF, 0.6422491311024257, 0.8815513118611533),
            ("OFF CI(2,1)", "twoWayAbsoluteSingle", dataOFF, 0.23632650993096038, 0.9308806162707826),
            ("OFF CI(3,1)", "twoWayConsistencySingle", dataOFF, 0.9772122437323929, 0.9939050316937094),
        ]
        for (label, formName, values, lo, hi) in ciCases {
            guard let sample = try? StatsSample.RepeatedMeasures(values) else {
                near(label, Double.nan, lo); continue
            }
            let result = StatsReliability.icc(sample, form: form(formName))
            near(label + " lo", result.lowerBound, max(0, min(1, lo)), tolerance: 1e-7)
            near(label + " hi", result.upperBound, max(0, min(1, hi)), tolerance: 1e-7)
        }

        // The finding dataOFF exists to demonstrate: a systematic between-
        // session offset is forgiven by consistency and caught by absolute
        // agreement. If these two converge, ICC(2,1) has lost its between-
        // repeats term -- which is the whole reason it is the form this
        // product reports.
        if let offSample = try? StatsSample.RepeatedMeasures(dataOFF) {
            let absolute = StatsReliability.icc(offSample, form: .twoWayAbsoluteSingle)
            let consistency = StatsReliability.icc(offSample, form: .twoWayConsistencySingle)
            checks += 1
            if consistency.value > absolute.value + 0.15 {
                print(String(
                    format: "  ok    session offset caught: ICC(3,1)=%.3f vs ICC(2,1)=%.3f",
                    consistency.value, absolute.value))
            } else {
                failures += 1
                print(String(
                    format: "  FAIL  session offset missed: ICC(3,1)=%.3f vs ICC(2,1)=%.3f",
                    consistency.value, absolute.value))
            }
        }


        // MARK: - Bland-Altman agreement and test-retest repeatability
        //
        // Reference values from an independent NumPy/SciPy transcription of
        // Bland & Altman (1986), including the limit-of-agreement standard
        // error that carries the uncertainty in sd itself -- dropping that
        // term is easy and understates the interval by about a third at small
        // n, which is exactly where it matters.
        //
        // pairB has deliberate proportional bias: the second method reads 12%
        // high, so the difference grows with magnitude and a single pair of
        // limits does not describe the data.

        print("")
        print("Agreement and repeatability vs an independent implementation")

        let pairAX: [Double] = [45.60973369029196, 45.5404685473503, 52.325711318995, 43.74256268337844, 62.09536563641655, 55.82997527927748, 33.795066221513686, 59.39315649553234, 38.924505754263166, 49.73578313113751, 49.470782125261884, 35.547291613743845, 71.50402908187, 50.575943796434196, 46.448287983400625, 61.43187401354107, 42.71697966840872, 39.81188072177393, 29.448081639640236, 58.10898257419236, 30.460561503963802, 49.49295619038026, 63.657661788436045, 40.60927201663221, 60.20680106784955, 65.40974040274163, 38.10358132809904, 50.23755087696538, 41.556731475259504, 22.86896161994531, 48.62555187731863, 42.54182596406861, 37.588378877313716, 55.34517993980226, 35.8838352152426, 55.35130683548817, 62.952562331798845, 50.542049582371504, 46.659546778857376, 53.398449745355556]
        let pairAY: [Double] = [46.531248468819584, 39.12950575664281, 47.53097890289091, 47.190532341044204, 65.03588888835948, 59.92687350091731, 38.60083303413851, 64.83201211779837, 38.087626341656225, 44.820984418744544, 57.66923700200666, 36.63259639943804, 71.42008780332736, 49.368423587993654, 44.310490710110585, 65.86154547831082, 43.5915014827664, 39.58083309201438, 30.43025604861768, 59.08910732631721, 35.11713000311713, 51.16022810437428, 67.30540349405727, 43.6364325514488, 61.58742496228201, 68.02982835040733, 42.747317528700236, 59.27839604854129, 48.74862956762035, 29.249379722717514, 53.88024256481512, 44.93378875861091, 40.43502227388684, 52.97314968032651, 42.52922761521116, 55.01023513161279, 59.24840231349366, 47.24727564300219, 51.28886867567693, 56.26696289712544]
        let pairBX: [Double] = [77.76058155071907, 33.34210916123007, 76.29372672742414, 16.01589822545111, 50.71685235805438, 30.292582945958017, 82.43566172834939, 50.67485978714599, 81.99918389144179, 66.65895244258878, 76.31399185945676, 52.016722925659344, 54.53593709199787, 84.39592646191846, 74.99479084817435, 42.23552375562929, 48.96162150726675, 75.20457900241273, 80.56663489976864, 71.23454761365417, 22.40108697647215, 53.45245117009206, 79.47800987348319, 24.315798155835957, 56.500906392260546, 27.316442643887466, 26.942698940704393, 74.11542140545593, 25.564663282584146, 55.67570533938614, 13.729828478835815, 36.26210633411692, 40.90403276786334, 52.06789328378659, 83.80095579658725, 74.27400173135636, 41.55024715398642, 55.69351796856388, 10.023889227151397, 56.07953953592983, 47.63357083198415, 80.58671306167142, 44.88384141576595, 28.488375028386137, 65.51961354930482]
        let pairBY: [Double] = [88.41051096400501, 34.812654441955274, 85.8201674170275, 16.16031773017169, 57.303465573993186, 34.66837944810133, 93.58073674021712, 57.131246421750184, 91.19539296880455, 74.11074982799938, 84.00823993346653, 60.35665181630582, 62.76608159813255, 90.38757441065093, 81.08608575593158, 47.74605897652256, 55.90648052449017, 85.2235511988862, 89.70308445707332, 77.94826723883524, 24.25881644165455, 59.50877001362281, 85.60946992646141, 27.475409934840997, 63.7231805205248, 29.50946203757178, 29.413821159683827, 83.92858292053873, 27.70288520564168, 63.73722176358087, 17.802807489267515, 40.62032238163786, 46.29113466313282, 57.70596466383734, 97.62702471781455, 82.16674916141541, 49.19057490613006, 62.20141163495756, 11.112022742149328, 63.73694207191018, 52.70897839174672, 92.52881622239595, 49.88584128748713, 31.610409161916678, 73.41937599492007]
        let pairCX: [Double] = [28.365988441009065, 15.52542533058622, 30.424471133199358, 37.821236992121115, 29.966430630788597, 28.081224516466772, 24.529629565746188, 28.71776764751736, 43.24295359578673, 28.74843223995212, 34.36483731953372, 31.284021523644824, 36.02126960808743, 24.400762307435134, 29.107050472654866, 23.66692918350644, 29.379061548490142, 29.853776163662637, 21.550225191703092, 16.150619654504098, 33.16403578261136, 18.282115730153986, 27.685406343821192, 34.66288337648507, 39.29657949996725]
        let pairCY: [Double] = [28.25706401595852, 15.37883821646192, 30.286381527931916, 38.06514131932946, 30.064261729620906, 28.01006279503977, 24.501254786962498, 28.701544378705677, 43.50977865859778, 28.818706960307917, 34.3310474257137, 31.136362664000874, 36.17157176522217, 24.27152352530413, 29.17529886462711, 23.820916375711512, 29.622656525019618, 29.874680507991048, 21.768259398318694, 16.266349538396792, 32.89186503367226, 18.41214253042344, 27.78168146112193, 34.5803247181944, 39.05014540781371]
        let repMatrix: [[Double]] = [
            [56.77235314637093, 57.86934547875176, 57.28792874329835, 58.179870358106314],
            [61.43981160031375, 57.453912692092196, 57.202026984481776, 57.29715495829112],
            [59.129611869792605, 61.90404081805065, 58.9022923835898, 58.82362517919077],
            [78.10223209452982, 77.67779937952353, 76.93799971118472, 79.0499117896326],
            [63.365148326761926, 63.108893935250556, 66.1046564412898, 64.57616118432156],
            [48.59292903478395, 48.009695718035005, 54.94466749542692, 48.796820826194946],
            [59.85408678399942, 59.13712746018102, 58.12495977258148, 63.40131980410239],
            [63.89252450518289, 59.70847880767808, 61.039862467501194, 64.88802840951506],
            [64.24801004305841, 65.22571241725909, 67.31941505403898, 62.61425184914371],
            [59.727170415375355, 61.01560447401323, 56.161730126145144, 64.22886182763752],
            [52.63297765338676, 58.98880185536719, 57.40688890655353, 60.16565511472648],
            [34.30657148943157, 31.74785821765356, 35.87683924170098, 34.261261808389975],
            [67.89969546814172, 63.875604663174876, 68.10066854835759, 67.85419354051434],
            [59.77957135352268, 59.877357535209526, 62.19028924909972, 58.5580088057072],
            [54.02693719519313, 53.93339605060149, 63.64562129926681, 52.99816195598492],
            [63.25605229535043, 61.578295450882905, 59.76557857851774, 63.00026550190057],
            [60.0401939821485, 61.33823552849922, 58.273063344413934, 60.36396819617806],
            [45.062564278795115, 43.30020402687186, 43.51018781688005, 42.212641406682074],
            [66.09007270361798, 60.36832288166062, 65.20798588485805, 61.9756794546971],
            [75.01393575089689, 70.45000999389127, 70.86366862839911, 72.29722522160544],
            [58.56519458135059, 58.938708859091335, 54.694493426465954, 58.419530210010166],
            [76.01279119791101, 76.24813566459244, 76.33808142136175, 77.10631259233367],
            [72.267939328046, 73.67724389138058, 75.39604694455159, 76.55442221391095],
            [59.79562527754924, 61.61526346153977, 58.44802877468568, 60.49475134162026],
            [41.63889638028427, 43.21790871890782, 44.76623705796071, 45.06565506285358],
            [51.449980155958734, 52.021756758052874, 55.529743336879115, 52.16995928505907],
            [54.90049970933797, 56.07078200530251, 54.78137603117504, 57.21115334289105],
            [51.092075053511465, 46.313804638137206, 50.74854172927163, 50.68041938602485],
            [42.22870665549426, 41.97788521266009, 42.04134390800034, 42.48637276298988],
            [58.25779406783012, 59.47813583272716, 59.196256001636364, 63.728372297880085],
        ]

        if let pairedA = try? StatsSample.Paired(a: pairAX, b: pairAY) {
            let r = StatsAgreement.analyse(pairedA)
            near("BA A bias", r.bias.estimate, 1.9191235298657303)
            near("BA A bias lo", r.bias.lowerBound, 0.744294687459043)
            near("BA A bias hi", r.bias.upperBound, 3.0939523722724176)
            near("BA A sd", r.differenceSD, 3.673457932758828)
            near("BA A LoA lower", r.lowerLimit.estimate, -5.280721717064532)
            near("BA A LoA lower CI lo", r.lowerLimit.lowerBound, -7.305377884318666)
            near("BA A LoA upper", r.upperLimit.estimate, 9.118968776795993)
            near("BA A LoA upper CI hi", r.upperLimit.upperBound, 11.143624944050128)
            near("BA A slope", r.proportionalBiasSlope, -0.01405278122136119)
            near("BA A slope p", r.proportionalBiasPValue, 0.8020204619738321, tolerance: 1e-7)
        }
        if let pairedB = try? StatsSample.Paired(a: pairBX, b: pairBY) {
            let r = StatsAgreement.analyse(pairedB)
            near("BA B bias", r.bias.estimate, 6.397548838431273)
            near("BA B bias lo", r.bias.lowerBound, 5.488653374890644)
            near("BA B bias hi", r.bias.upperBound, 7.3064443019719025)
            near("BA B sd", r.differenceSD, 3.025282434861472)
            near("BA B LoA lower", r.lowerLimit.estimate, 0.46810422304114585)
            near("BA B LoA lower CI lo", r.lowerLimit.lowerBound, -1.0967757957957323)
            near("BA B LoA upper", r.upperLimit.estimate, 12.326993453821402)
            near("BA B LoA upper CI hi", r.upperLimit.upperBound, 13.891873472658279)
            near("BA B slope", r.proportionalBiasSlope, 0.11369914881426786)
            near("BA B slope p", r.proportionalBiasPValue, 7.219407538932969e-15, tolerance: 1e-7)
        }
        if let pairedC = try? StatsSample.Paired(a: pairCX, b: pairCY) {
            let r = StatsAgreement.analyse(pairedC)
            near("BA C bias", r.bias.estimate, 0.01818905324051947)
            near("BA C bias lo", r.bias.lowerBound, -0.04568025533193181)
            near("BA C bias hi", r.bias.upperBound, 0.08205836181297074)
            near("BA C sd", r.differenceSD, 0.1547297666656413)
            near("BA C LoA lower", r.lowerLimit.estimate, -0.2850757167604237)
            near("BA C LoA lower CI lo", r.lowerLimit.lowerBound, -0.3957146122086497)
            near("BA C LoA upper", r.upperLimit.estimate, 0.3214538232414626)
            near("BA C LoA upper CI hi", r.upperLimit.upperBound, 0.43209271868968857)
            near("BA C slope", r.proportionalBiasSlope, 2.7789704149393248e-05)
            near("BA C slope p", r.proportionalBiasPValue, 0.9953708004319173, tolerance: 1e-7)
        }
        if let repSample = try? StatsSample.RepeatedMeasures(repMatrix) {
            let r = StatsRepeatability.analyse(repSample)
            near("REP sem", r.sem, 2.114527257900553)
            near("REP tem", r.tem, 2.133976019560088)
            near("REP relative tem", r.relativeTEM ?? -1, 0.03629294876015784)
            near("REP repeatability coefficient", r.repeatabilityCoefficient, 5.861062826832029)
            near("REP smallest detectable change", r.smallestDetectableChange, 5.861062826832029)
            near("REP grand mean", r.grandMean, 58.79863974852197)
        }

        // pairB must be flagged for proportional bias and pairA must not.
        // A method that flags everything, or nothing, is not a test.
        if let pb = try? StatsSample.Paired(a: pairBX, b: pairBY),
           let pa = try? StatsSample.Paired(a: pairAX, b: pairAY) {
            let rb = StatsAgreement.analyse(pb)
            let ra = StatsAgreement.analyse(pa)
            checks += 1
            if rb.hasProportionalBias && !ra.hasProportionalBias {
                print("  ok    proportional bias flagged on B, not on A")
            } else {
                failures += 1
                print("  FAIL  proportional bias detection: "
                    + "B=\(rb.hasProportionalBias) A=\(ra.hasProportionalBias)")
            }
        }

        // A change below the smallest detectable change must be reported as
        // indistinguishable, not as a small improvement -- and with no
        // repeatability figure at all the verdict must be `unknown`, which is
        // a different statement from "it did not move".
        if let repSample = try? StatsSample.RepeatedMeasures(repMatrix) {
            let r = StatsRepeatability.analyse(repSample)
            checks += 1
            let small = StatsRepeatability.classify(
                change: r.smallestDetectableChange * 0.5, repeatability: r)
            let large = StatsRepeatability.classify(
                change: r.smallestDetectableChange * 1.5, repeatability: r)
            let none = StatsRepeatability.classify(change: 99, repeatability: nil)
            if small == .indistinguishable && large == .detected && none == .unknown {
                print("  ok    change classification separates noise, signal and ignorance")
            } else {
                failures += 1
                print("  FAIL  change classification: \(small) \(large) \(none)")
            }
        }

        print("\n\(checks - failures)/\(checks) checks passed")
        if failures > 0 {
            print("\(failures) FAILED")
            exit(1)
        }
    }
}
