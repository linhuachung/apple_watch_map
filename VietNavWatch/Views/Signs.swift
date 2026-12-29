import SwiftUI

struct TriangleShape: Shape {
    var pointingDown = false
    func path(in r: CGRect) -> Path {
        var p = Path()
        if pointingDown {
            p.move(to: CGPoint(x: r.minX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
        } else {
            p.move(to: CGPoint(x: r.midX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        }
        p.closeSubpath()
        return p
    }
}

struct OctagonShape: Shape {
    func path(in r: CGRect) -> Path {
        let c = r.width * 0.2929
        var p = Path()
        p.move(to: CGPoint(x: r.minX + c, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - c, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY + c))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - c))
        p.addLine(to: CGPoint(x: r.maxX - c, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + c, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY - c))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + c))
        p.closeSubpath()
        return p
    }
}

/// Biển giới hạn tốc độ kiểu Việt Nam: nền trắng, viền đỏ.
struct SpeedLimitSign: View {
    let limit: Int
    var size: CGFloat = 38
    var blink = false

    var body: some View {
        ZStack {
            Circle().fill(.white)
            Circle().strokeBorder(.red, lineWidth: size * 0.14)
            Text("\(limit)")
                .font(.system(size: size * 0.42, weight: .heavy, design: .rounded))
                .foregroundStyle(.black)
                .minimumScaleFactor(0.6)
        }
        .frame(width: size, height: size)
        .opacity(blink ? 0.75 : 1)
    }
}

/// Biển cho từng loại cảnh báo: biển dừng, nhường đường, biển cảnh báo tam giác, camera...
struct HazardSign: View {
    let kind: HazardKind
    var limit: Int?
    var size: CGFloat = 34

    var body: some View {
        switch kind {
        case .stop:
            ZStack {
                OctagonShape().fill(.red)
                OctagonShape().stroke(.white, lineWidth: 1.5)
                Text("STOP")
                    .font(.system(size: size * 0.27, weight: .black))
                    .foregroundStyle(.white)
            }
            .frame(width: size, height: size)
        case .giveWay:
            ZStack {
                TriangleShape(pointingDown: true).fill(.white)
                TriangleShape(pointingDown: true).stroke(.red, lineWidth: size * 0.12)
            }
            .frame(width: size, height: size * 0.9)
        case .speedSign:
            SpeedLimitSign(limit: limit ?? 0, size: size)
        case .speedCamera, .redLightCamera:
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.16).fill(.blue)
                RoundedRectangle(cornerRadius: size * 0.16).stroke(.white, lineWidth: 1.5)
                Image(systemName: "camera.fill")
                    .font(.system(size: size * 0.5))
                    .foregroundStyle(.white)
            }
            .frame(width: size, height: size)
        default:
            // Biển cảnh báo nguy hiểm: tam giác nền vàng, viền đỏ.
            ZStack {
                TriangleShape().fill(.yellow)
                TriangleShape().stroke(.red, lineWidth: size * 0.1)
                Image(systemName: kind.symbol)
                    .font(.system(size: size * 0.36, weight: .bold))
                    .foregroundStyle(.black)
                    .offset(y: size * 0.12)
            }
            .frame(width: size, height: size * 0.9)
        }
    }
}

/// Chấm nhỏ trên bản đồ.
struct HazardDot: View {
    let kind: HazardKind
    var body: some View {
        HazardSign(kind: kind, limit: nil, size: 22)
            .shadow(radius: 2)
    }
}

/// Biển cho khung giờ cấm: cấm xe (nền trắng, viền đỏ, hình đen), cấm đỗ (nền xanh, viền đỏ, một gạch chéo đỏ), cấm đi ngược chiều (nền đỏ, vạch trắng).
/// Hình xe là hình vẽ của app (VehicleGlyph), chưa đối chiếu với hình chuẩn trong phụ lục QCVN 41:2024. Xem docs/SIGNS.md.
struct RestrictionSign: View {
    let kind: RestrictionKind
    var vehicle: VehicleType = .car
    var size: CGFloat = 34
    /// Luật chưa xác minh: giữ biển rõ nét nhưng thêm viền nét đứt và dấu "?" để người lái không nhầm là đã chắc chắn.
    var unverified = false

    private let red = Color(red: 0.85, green: 0.10, blue: 0.10)
    private let blue = Color(red: 0.05, green: 0.30, blue: 0.75)

    var body: some View {
        ZStack {
            sign.clipShape(Circle())
            if unverified {
                Circle().strokeBorder(Color.black, style: StrokeStyle(lineWidth: max(1.5, size * 0.07), dash: [3, 2]))
                Text("?")
                    .font(.system(size: size * 0.38, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: size * 0.42, height: size * 0.42)
                    .background(Circle().fill(Color.black))
                    .offset(x: size * 0.36, y: size * 0.36)
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        let base: String
        switch kind {
        case .vehicleBan: base = tr("Cấm \(vehicle.title.lowercased()) theo giờ", "Timed \(vehicle.title.lowercased()) ban")
        case .noParking: base = tr("Cấm đỗ xe", "No parking")
        case .oneWay: base = tr("Cấm đi ngược chiều", "No entry")
        }
        return unverified ? base + tr(", chưa xác minh", ", unverified") : base
    }

    @ViewBuilder private var sign: some View {
        ZStack {
            switch kind {
            case .vehicleBan:
                // QCVN 41:2024 Phụ lục M.1: đường kính 10z, vòng đỏ 1,43z, gạch chéo đỏ 0,7z từ trên-trái xuống dưới-phải, hình xe đen.
                Circle().fill(red)
                Circle().fill(.white).frame(width: size * 0.7142, height: size * 0.7142)
                Rectangle().fill(red)
                    .frame(width: size * 0.07, height: size * 1.1)
                    .rotationEffect(.degrees(-45))
                VehicleGlyph(vehicle: vehicle, diameter: size)
            case .noParking:
                Circle().fill(red)
                Circle().fill(blue).frame(width: size * 0.7142, height: size * 0.7142)
                Rectangle().fill(red)
                    .frame(width: size * 0.07, height: size * 1.1)
                    .rotationEffect(.degrees(-45))
            case .oneWay:
                Circle().fill(red)
                Rectangle().fill(.white).frame(width: size * 0.7, height: size * 0.143)
            }
        }
        .frame(width: size, height: size)
    }
}

/// Hình xe trong biển cấm, dò viền từ hình trong Phụ lục M.1 của QCVN 41:2024/BGTVT
/// (Thông tư 51/2024/TT-BGTVT, Công báo số 1363+1364 ngày 19/12/2024, trang 45-47).
/// Toạ độ chuẩn hoá 0...1 theo khung của từng hình. Bản dò từ ảnh nên độ phân giải bị giới hạn bởi ảnh gốc.
/// Bề rộng chuẩn trên biển đường kính 10z: xe tải 6z, ô tô 4,5z, xe máy 5,4z (xem `widthInZ`).
enum VehicleGlyphData {
    static let truck: [[CGPoint]] = [
        [CGPoint(x: 0.3117, y: 0.0), CGPoint(x: 0.3074, y: 0.1227), CGPoint(x: 0.187, y: 0.1227), CGPoint(x: 0.184, y: 0.1448), CGPoint(x: 0.1667, y: 0.1448), CGPoint(x: 0.108, y: 0.4417), CGPoint(x: 0.0296, y: 0.4479), CGPoint(x: 0.0296, y: 0.7853), CGPoint(x: 0.0, y: 0.7853), CGPoint(x: 0.0, y: 0.8528), CGPoint(x: 0.1531, y: 0.8528), CGPoint(x: 0.1667, y: 0.9178), CGPoint(x: 0.1667, y: 0.9755), CGPoint(x: 0.1914, y: 0.9853), CGPoint(x: 0.2056, y: 1.0), CGPoint(x: 0.2519, y: 0.9877), CGPoint(x: 0.2796, y: 0.9202), CGPoint(x: 0.2858, y: 0.8528), CGPoint(x: 0.3167, y: 0.8466), CGPoint(x: 0.3179, y: 0.7791), CGPoint(x: 0.721, y: 0.7791), CGPoint(x: 0.721, y: 0.9055), CGPoint(x: 0.7531, y: 0.9853), CGPoint(x: 0.7685, y: 1.0), CGPoint(x: 0.8333, y: 0.9791), CGPoint(x: 0.8333, y: 0.9301), CGPoint(x: 0.8475, y: 0.8933), CGPoint(x: 0.8488, y: 0.7791), CGPoint(x: 1.0, y: 0.7791), CGPoint(x: 1.0, y: 0.0)]
    ]
    static let car: [[CGPoint]] = [
        [CGPoint(x: 0.2193, y: 0.0), CGPoint(x: 0.1718, y: 0.0019), CGPoint(x: 0.1227, y: 0.0686), CGPoint(x: 0.0736, y: 0.4416), CGPoint(x: 0.0196, y: 0.4731), CGPoint(x: 0.0, y: 0.5139), CGPoint(x: 0.0, y: 0.7273), CGPoint(x: 0.0409, y: 0.7922), CGPoint(x: 0.0409, y: 0.9592), CGPoint(x: 0.0589, y: 0.9777), CGPoint(x: 0.0589, y: 1.0), CGPoint(x: 0.1915, y: 1.0), CGPoint(x: 0.2062, y: 0.974), CGPoint(x: 0.2095, y: 0.7922), CGPoint(x: 0.4697, y: 0.8182), CGPoint(x: 0.6939, y: 0.8089), CGPoint(x: 0.7905, y: 0.7904), CGPoint(x: 0.7938, y: 0.961), CGPoint(x: 0.8167, y: 1.0), CGPoint(x: 0.9345, y: 1.0), CGPoint(x: 0.9345, y: 0.9852), CGPoint(x: 0.9591, y: 0.9647), CGPoint(x: 0.9607, y: 0.7922), CGPoint(x: 1.0, y: 0.731), CGPoint(x: 1.0, y: 0.5102), CGPoint(x: 0.9804, y: 0.4712), CGPoint(x: 0.9345, y: 0.4416), CGPoint(x: 0.9329, y: 0.397), CGPoint(x: 0.9182, y: 0.3915), CGPoint(x: 0.8789, y: 0.0668), CGPoint(x: 0.8298, y: 0.0148), CGPoint(x: 0.8298, y: 0.0019)],
        [CGPoint(x: 0.2897, y: 0.0853), CGPoint(x: 0.7119, y: 0.0853), CGPoint(x: 0.7136, y: 0.0946), CGPoint(x: 0.7774, y: 0.1058), CGPoint(x: 0.8183, y: 0.1503), CGPoint(x: 0.8511, y: 0.3673), CGPoint(x: 0.8347, y: 0.397), CGPoint(x: 0.7218, y: 0.3896), CGPoint(x: 0.1686, y: 0.397), CGPoint(x: 0.1506, y: 0.3451), CGPoint(x: 0.1751, y: 0.2597), CGPoint(x: 0.1833, y: 0.1614), CGPoint(x: 0.2275, y: 0.1039)],
        [CGPoint(x: 0.1342, y: 0.5121), CGPoint(x: 0.162, y: 0.5213), CGPoint(x: 0.1882, y: 0.5492), CGPoint(x: 0.1882, y: 0.6048), CGPoint(x: 0.1538, y: 0.6382), CGPoint(x: 0.1146, y: 0.6382), CGPoint(x: 0.0851, y: 0.6197), CGPoint(x: 0.0769, y: 0.5492)],
        [CGPoint(x: 0.3339, y: 0.5121), CGPoint(x: 0.6694, y: 0.5121), CGPoint(x: 0.6759, y: 0.5213), CGPoint(x: 0.743, y: 0.5213), CGPoint(x: 0.7447, y: 0.5362), CGPoint(x: 0.257, y: 0.5362), CGPoint(x: 0.2602, y: 0.5195)],
        [CGPoint(x: 0.8625, y: 0.5121), CGPoint(x: 0.9264, y: 0.5492), CGPoint(x: 0.9165, y: 0.6178), CGPoint(x: 0.8789, y: 0.6382), CGPoint(x: 0.8314, y: 0.6289), CGPoint(x: 0.8134, y: 0.5955), CGPoint(x: 0.8134, y: 0.5492)],
        [CGPoint(x: 0.2602, y: 0.5955), CGPoint(x: 0.7398, y: 0.5955), CGPoint(x: 0.7447, y: 0.6289), CGPoint(x: 0.257, y: 0.6289)],
        [CGPoint(x: 0.2602, y: 0.6865), CGPoint(x: 0.7414, y: 0.6865), CGPoint(x: 0.7447, y: 0.7013), CGPoint(x: 0.6858, y: 0.7124), CGPoint(x: 0.545, y: 0.7217), CGPoint(x: 0.3175, y: 0.7124), CGPoint(x: 0.2586, y: 0.7013)]
    ]
    static let moto: [[CGPoint]] = [
        [CGPoint(x: 0.5386, y: 0.0), CGPoint(x: 0.5208, y: 0.046), CGPoint(x: 0.5277, y: 0.0983), CGPoint(x: 0.5482, y: 0.1039), CGPoint(x: 0.5482, y: 0.1351), CGPoint(x: 0.583, y: 0.1838), CGPoint(x: 0.596, y: 0.1866), CGPoint(x: 0.596, y: 0.2316), CGPoint(x: 0.566, y: 0.2914), CGPoint(x: 0.5079, y: 0.2638), CGPoint(x: 0.4258, y: 0.2647), CGPoint(x: 0.3896, y: 0.3051), CGPoint(x: 0.3349, y: 0.4182), CGPoint(x: 0.3165, y: 0.4274), CGPoint(x: 0.2994, y: 0.4899), CGPoint(x: 0.2584, y: 0.489), CGPoint(x: 0.2529, y: 0.4761), CGPoint(x: 0.2187, y: 0.4669), CGPoint(x: 0.1675, y: 0.4669), CGPoint(x: 0.0957, y: 0.4899), CGPoint(x: 0.0923, y: 0.5239), CGPoint(x: 0.1025, y: 0.5358), CGPoint(x: 0.2037, y: 0.5147), CGPoint(x: 0.2632, y: 0.5331), CGPoint(x: 0.2597, y: 0.5561), CGPoint(x: 0.2427, y: 0.5671), CGPoint(x: 0.2256, y: 0.5496), CGPoint(x: 0.1593, y: 0.5404), CGPoint(x: 0.0977, y: 0.5588), CGPoint(x: 0.0704, y: 0.5772), CGPoint(x: 0.0287, y: 0.6342), CGPoint(x: 0.0082, y: 0.6893), CGPoint(x: 0.0, y: 0.7307), CGPoint(x: 0.0014, y: 0.8483), CGPoint(x: 0.015, y: 0.8483), CGPoint(x: 0.0355, y: 0.9173), CGPoint(x: 0.0636, y: 0.954), CGPoint(x: 0.1012, y: 0.9743), CGPoint(x: 0.1012, y: 0.9899), CGPoint(x: 0.1777, y: 1.0), CGPoint(x: 0.1825, y: 0.9899), CGPoint(x: 0.244, y: 0.9899), CGPoint(x: 0.244, y: 0.9743), CGPoint(x: 0.2734, y: 0.954), CGPoint(x: 0.3096, y: 0.8943), CGPoint(x: 0.3213, y: 0.8943), CGPoint(x: 0.3363, y: 0.8061), CGPoint(x: 0.337, y: 0.7289), CGPoint(x: 0.3213, y: 0.6847), CGPoint(x: 0.3213, y: 0.648), CGPoint(x: 0.3096, y: 0.648), CGPoint(x: 0.3021, y: 0.6158), CGPoint(x: 0.2823, y: 0.602), CGPoint(x: 0.2884, y: 0.5744), CGPoint(x: 0.3021, y: 0.5634), CGPoint(x: 0.3158, y: 0.5699), CGPoint(x: 0.3165, y: 0.5882), CGPoint(x: 0.3336, y: 0.5882), CGPoint(x: 0.3896, y: 0.682), CGPoint(x: 0.4012, y: 0.7417), CGPoint(x: 0.4238, y: 0.7426), CGPoint(x: 0.4463, y: 0.807), CGPoint(x: 0.661, y: 0.8088), CGPoint(x: 0.6787, y: 0.8824), CGPoint(x: 0.6904, y: 0.8824), CGPoint(x: 0.7211, y: 0.9449), CGPoint(x: 0.7635, y: 0.9743), CGPoint(x: 0.7635, y: 0.9899), CGPoint(x: 0.9002, y: 0.9899), CGPoint(x: 0.9002, y: 0.9743), CGPoint(x: 0.9364, y: 0.954), CGPoint(x: 0.9651, y: 0.9164), CGPoint(x: 0.9863, y: 0.8686), CGPoint(x: 0.9993, y: 0.8153), CGPoint(x: 1.0, y: 0.7289), CGPoint(x: 0.972, y: 0.6342), CGPoint(x: 0.9159, y: 0.568), CGPoint(x: 0.8988, y: 0.5671), CGPoint(x: 0.9173, y: 0.5579), CGPoint(x: 0.9173, y: 0.5239), CGPoint(x: 0.8988, y: 0.5119), CGPoint(x: 0.89, y: 0.489), CGPoint(x: 0.8237, y: 0.4752), CGPoint(x: 0.8134, y: 0.4301), CGPoint(x: 0.7881, y: 0.4301), CGPoint(x: 0.769, y: 0.4476), CGPoint(x: 0.7539, y: 0.4274), CGPoint(x: 0.7396, y: 0.2849), CGPoint(x: 0.6849, y: 0.1608), CGPoint(x: 0.6719, y: 0.1608), CGPoint(x: 0.6562, y: 0.136), CGPoint(x: 0.6377, y: 0.1351), CGPoint(x: 0.6439, y: 0.0643), CGPoint(x: 0.6302, y: 0.0276), CGPoint(x: 0.6131, y: 0.0156), CGPoint(x: 0.6131, y: 0.0)],
        [CGPoint(x: 0.4819, y: 0.3199), CGPoint(x: 0.5694, y: 0.3658), CGPoint(x: 0.5878, y: 0.3658), CGPoint(x: 0.6097, y: 0.3428), CGPoint(x: 0.6425, y: 0.3971), CGPoint(x: 0.6494, y: 0.4274), CGPoint(x: 0.5858, y: 0.4476), CGPoint(x: 0.5386, y: 0.4577), CGPoint(x: 0.4511, y: 0.3842), CGPoint(x: 0.4012, y: 0.3842), CGPoint(x: 0.4252, y: 0.3336), CGPoint(x: 0.4511, y: 0.3382), CGPoint(x: 0.4614, y: 0.3217)],
        [CGPoint(x: 0.8031, y: 0.5312), CGPoint(x: 0.8387, y: 0.5404), CGPoint(x: 0.7498, y: 0.5671), CGPoint(x: 0.7368, y: 0.5699), CGPoint(x: 0.7362, y: 0.5588)],
        [CGPoint(x: 0.4327, y: 0.5404), CGPoint(x: 0.4969, y: 0.5469), CGPoint(x: 0.4956, y: 0.5579), CGPoint(x: 0.4388, y: 0.5699), CGPoint(x: 0.4388, y: 0.6222), CGPoint(x: 0.4122, y: 0.5542), CGPoint(x: 0.4135, y: 0.5423)],
        [CGPoint(x: 0.8647, y: 0.5404), CGPoint(x: 0.8797, y: 0.5404), CGPoint(x: 0.8797, y: 0.5496), CGPoint(x: 0.8633, y: 0.5496)],
        [CGPoint(x: 0.6986, y: 0.5993), CGPoint(x: 0.7095, y: 0.614), CGPoint(x: 0.6904, y: 0.6461), CGPoint(x: 0.6787, y: 0.6461), CGPoint(x: 0.663, y: 0.7601), CGPoint(x: 0.6459, y: 0.7601), CGPoint(x: 0.6514, y: 0.7004)],
        [CGPoint(x: 0.1675, y: 0.6232), CGPoint(x: 0.1969, y: 0.625), CGPoint(x: 0.2098, y: 0.6415), CGPoint(x: 0.1763, y: 0.705), CGPoint(x: 0.1319, y: 0.7279), CGPoint(x: 0.1319, y: 0.8107), CGPoint(x: 0.1593, y: 0.8254), CGPoint(x: 0.2051, y: 0.8254), CGPoint(x: 0.2276, y: 0.7831), CGPoint(x: 0.2276, y: 0.7353), CGPoint(x: 0.2139, y: 0.7096), CGPoint(x: 0.2447, y: 0.671), CGPoint(x: 0.2597, y: 0.6912), CGPoint(x: 0.2768, y: 0.7518), CGPoint(x: 0.2679, y: 0.818), CGPoint(x: 0.2597, y: 0.8502), CGPoint(x: 0.2324, y: 0.8869), CGPoint(x: 0.1763, y: 0.9164), CGPoint(x: 0.1196, y: 0.898), CGPoint(x: 0.0841, y: 0.8594), CGPoint(x: 0.0629, y: 0.7877), CGPoint(x: 0.0772, y: 0.6893), CGPoint(x: 0.1059, y: 0.6526)],
        [CGPoint(x: 0.8154, y: 0.6232), CGPoint(x: 0.8715, y: 0.6324), CGPoint(x: 0.9228, y: 0.6912), CGPoint(x: 0.9364, y: 0.7463), CGPoint(x: 0.9351, y: 0.8134), CGPoint(x: 0.9228, y: 0.8502), CGPoint(x: 0.8941, y: 0.8888), CGPoint(x: 0.8565, y: 0.898), CGPoint(x: 0.8387, y: 0.9173), CGPoint(x: 0.7826, y: 0.898), CGPoint(x: 0.7519, y: 0.8621), CGPoint(x: 0.7334, y: 0.8336), CGPoint(x: 0.7368, y: 0.8088), CGPoint(x: 0.7642, y: 0.8088), CGPoint(x: 0.7881, y: 0.8438), CGPoint(x: 0.8339, y: 0.8529), CGPoint(x: 0.8612, y: 0.8456), CGPoint(x: 0.8612, y: 0.829), CGPoint(x: 0.8831, y: 0.7969), CGPoint(x: 0.8797, y: 0.7335), CGPoint(x: 0.8612, y: 0.6958), CGPoint(x: 0.7915, y: 0.6875), CGPoint(x: 0.7744, y: 0.6572), CGPoint(x: 0.7758, y: 0.6434)],
        [CGPoint(x: 0.7416, y: 0.6893), CGPoint(x: 0.7656, y: 0.7188), CGPoint(x: 0.7601, y: 0.7555), CGPoint(x: 0.7266, y: 0.7601)]
    ]
    static let truckAspect: CGFloat = 1.9877
    static let carAspect: CGFloat = 1.1336
    static let motoAspect: CGFloat = 1.3447
}

struct VehicleGlyphShape: Shape {
    let loops: [[CGPoint]]
    func path(in rect: CGRect) -> Path {
        var p = Path()
        for l in loops {
            let pts = l.map { CGPoint(x: rect.minX + $0.x * rect.width, y: rect.minY + $0.y * rect.height) }
            p.addLines(pts)
            p.closeSubpath()
        }
        return p
    }
}

/// Hình xe đặt giữa biển: rộng `widthInZ` phần trăm của đường kính (z = đường kính / 10).
struct VehicleGlyph: View {
    let vehicle: VehicleType
    let diameter: CGFloat

    private var data: (loops: [[CGPoint]], aspect: CGFloat, widthInZ: CGFloat) {
        switch vehicle {
        case .truck: return (VehicleGlyphData.truck, VehicleGlyphData.truckAspect, 6.0)
        case .car: return (VehicleGlyphData.car, VehicleGlyphData.carAspect, 4.5)
        case .motorcycle: return (VehicleGlyphData.moto, VehicleGlyphData.motoAspect, 5.4)
        }
    }

    var body: some View {
        let d = data
        let w = diameter * d.widthInZ / 10
        VehicleGlyphShape(loops: d.loops)
            .fill(Color.black, style: FillStyle(eoFill: true))
            .frame(width: w, height: w / d.aspect)
            .accessibilityHidden(true)
    }
}
