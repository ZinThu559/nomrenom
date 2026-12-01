/**
 * NomReNom - Static Data Catalog
 * Near-expiry & Imperfect Snack Marketplace for Students
 * Store Counter Pickup Only • Zero Shipping
 */

// Demo catalog: best-before dates are relative to today so listings never show as expired.
function inDays(n) {
    const d = new Date();
    d.setDate(d.getDate() + n);
    return d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0');
}

const NOMRENOM_DATA = {
    // Optional Google Apps Script Webhook URL for instant Google Sheet sync
    sheetWebhook: "",

    categories: [
        {
            id: 1,
            name: "Biscuits & Cookies",
            slug: "biscuits-cookies",
            description: "Crumbled cookies, cracked wafers, and dented box packs that taste 100% delicious.",
            icon: "bi-cookie"
        },
        {
            id: 2,
            name: "Chocolates & Sweets",
            slug: "chocolates-sweets",
            description: "Chocolate bars and truffles that melted and re-set in storage. Rich in flavor and 100% safe.",
            icon: "bi-heart-fill"
        },
        {
            id: 3,
            name: "Chips & Savory Snacks",
            slug: "chips-savory",
            description: "Slightly wrinkled foil bags, dented snack canisters, and crunchy salted potato crisps.",
            icon: "bi-cup-straw"
        },
        {
            id: 4,
            name: "Imported Asian Snacks",
            slug: "imported-asian-snacks",
            description: "Japanese and Korean snacks with 1 month down to 7 days before printed date.",
            icon: "bi-globe-asia-australia"
        },
        {
            id: 5,
            name: "Packaged Breads & Buns",
            slug: "packaged-pastries",
            description: "Individually sealed choco-pies, brioche buns, and waffles with 7 to 14 days left.",
            icon: "bi-basket2-fill"
        },
        {
            id: 6,
            name: "Drinks & Beverages",
            slug: "drinks-beverages",
            description: "Dented soda cans, iced teas, and fruit juices approaching printed best-before date.",
            icon: "bi-cup-hot-fill"
        }
    ],

    stores: [
        {
            id: 1,
            name: "Siêu thị Luxy – Điện Biên Phủ Hub",
            slug: "sieu-thi-luxy-binh-thanh",
            description: "Partner supermarket on Điện Biên Phủ corridor near HUTECH & UEF. Provides express counter pickup for near-expiry packs, dented packaging snacks, and pantry items at 50% off.",
            address: "475A Điện Biên Phủ, Phường 25, Bình Thạnh (Near HUTECH & UEF)",
            district: "Bình Thạnh District",
            city: "Ho Chi Minh City",
            phone: "028 3512 0789",
            email: "luxy.binhthanh@nomrenom.vn",
            opening_time: "07:00",
            closing_time: "23:00",
            logo_url: "assets/img/bakeries/bakery-logo-1.svg",
            image_url: "assets/img/bakeries/bakery-store-1.jpg"
        },
        {
            id: 2,
            name: "Hashiko Mart – Ung Văn Khiêm Hub",
            slug: "hashiko-mart-binh-thanh",
            description: "Specialty Asian grocery & snack mart on Ung Văn Khiêm near UTH & FTU2. Stocks discounted surplus near-expiry snacks, confectionery, and savory packs.",
            address: "82 Ung Văn Khiêm, Phường 25, Bình Thạnh (Near UTH & FTU2)",
            district: "Bình Thạnh District",
            city: "Ho Chi Minh City",
            phone: "028 3899 4455",
            email: "hashiko.binhthanh@nomrenom.vn",
            opening_time: "06:30",
            closing_time: "23:00",
            logo_url: "assets/img/bakeries/bakery-logo-2.svg",
            image_url: "assets/img/bakeries/bakery-store-2.jpg"
        },
        {
            id: 3,
            name: "Siêu thị Genshai – Bình Thạnh Hub",
            slug: "sieu-thi-genshai-binh-thanh",
            description: "Supermarket partner near Hồng Bàng (HIU) & Văn Lang campuses. Specializes in damaged packaging packs, dented outer cartons, and shelf clearances at half price.",
            address: "215 Điện Biên Phủ, Phường 15, Bình Thạnh (Near Hồng Bàng & Văn Lang)",
            district: "Bình Thạnh District",
            city: "Ho Chi Minh City",
            phone: "028 3514 6622",
            email: "genshai.binhthanh@nomrenom.vn",
            opening_time: "08:00",
            closing_time: "22:00",
            logo_url: "assets/img/bakeries/bakery-logo-3.svg",
            image_url: "assets/img/bakeries/bakery-store-3.jpg"
        }
    ],

    snacks: [
        {
            id: 1,
            bakery_id: 1,
            category_id: 1,
            name: "Glico Pocky Strawberry Biscuit Sticks (Family Pack)",
            slug: "pocky-strawberry-family",
            box_type: "dented_box",
            condition_grade: "dented_box",
            condition_label: "Dented Packaging",
            expiry_date: inDays(15),
            price: 14000,
            original_value: 38000,
            description: "Crispy biscuit sticks coated in sweet strawberry cream. Outer carton box has a squished top-right corner from pallet transport.",
            defect_notes: "Outer cardboard box has a noticeable crease/dent on the top corner. The internal silver foil packet is 100% airtight, factory sealed, and crisp.",
            image_url: "assets/img/snacks/pocky_strawberry_dented.jpg",
            available_qty: 6,
            category_name: "Biscuits & Cookies",
            store_name: "Siêu thị Luxy – Điện Biên Phủ Hub",
            district: "Bình Thạnh District",
            store_address: "475A Điện Biên Phủ, Phường 25, Bình Thạnh (Near HUTECH & UEF)",
            store_phone: "028 3512 0789"
        },
        {
            id: 2,
            bakery_id: 2,
            category_id: 1,
            name: "Oreo Vanilla Creme Cookies (Pack of 3)",
            slug: "oreo-vanilla-pack-3",
            box_type: "crumbled_biscuits",
            condition_grade: "crumbled_biscuits",
            condition_label: "Crumbled / Broken",
            expiry_date: inDays(22),
            price: 12000,
            original_value: 32000,
            description: "Classic chocolate sandwich cookies with smooth vanilla creme. Several cookies were cracked into pieces during shipping.",
            defect_notes: "Approximately 40% of the cookies inside are broken or crumbled. Still 100% fresh, crunchy, and perfect for dipping into milk.",
            image_url: "assets/img/snacks/oreo_crumbled_cookies.jpg",
            available_qty: 12,
            category_name: "Biscuits & Cookies",
            store_name: "Hashiko Mart – Ung Văn Khiêm Hub",
            district: "Bình Thạnh District",
            store_address: "82 Ung Văn Khiêm, Phường 25, Bình Thạnh (Near UTH & FTU2)",
            store_phone: "028 3899 4455"
        },
        {
            id: 3,
            bakery_id: 3,
            category_id: 2,
            name: "Nestle KitKat Chunky Milk Chocolate (Box of 4)",
            slug: "kitkat-chunky-box-4",
            box_type: "melted_reset",
            condition_grade: "melted_reset",
            condition_label: "Melted & Re-set",
            expiry_date: inDays(26),
            price: 18000,
            original_value: 48000,
            description: "Crispy wafer finger covered in thick milk chocolate. Melted and re-solidified in air-conditioned storage.",
            defect_notes: "Chocolate coating shows light cocoa bloom and uneven surface after melting and re-setting in cool air. Crisp wafer texture inside is completely unaffected.",
            image_url: "assets/img/snacks/kitkat_melted_set.jpg",
            available_qty: 6,
            category_name: "Chocolates & Sweets",
            store_name: "Siêu thị Genshai – Bình Thạnh Hub",
            district: "Bình Thạnh District",
            store_address: "215 Điện Biên Phủ, Phường 15, Bình Thạnh (Near Hồng Bàng & Văn Lang)",
            store_phone: "028 3514 6622"
        },
        {
            id: 4,
            bakery_id: 1,
            category_id: 3,
            name: "Lay's Magic Masala Potato Chips (Buddy Pack)",
            slug: "lays-truffle-canister",
            box_type: "dented_box",
            condition_grade: "dented_box",
            condition_label: "Dented Packaging",
            expiry_date: inDays(11),
            price: 15000,
            original_value: 35000,
            description: "Crunchy potato crisps with savory seasoning. Outer foil bag has cosmetic creases on the upper seam.",
            defect_notes: "Outer foil bag has cosmetic creases and slight crinkle on the top seam. Nitrogen cushion seal is 100% intact, chips are perfectly crispy.",
            image_url: "assets/img/snacks/lays_magic_masala.jpg",
            available_qty: 5,
            category_name: "Chips & Savory Snacks",
            store_name: "Siêu thị Luxy – Điện Biên Phủ Hub",
            district: "Bình Thạnh District",
            store_address: "475A Điện Biên Phủ, Phường 25, Bình Thạnh (Near HUTECH & UEF)",
            store_phone: "028 3512 0789"
        },
        {
            id: 5,
            bakery_id: 3,
            category_id: 2,
            name: "Meiji Meltykiss Creamy Milk Chocolate (Box of 5)",
            slug: "meiji-meltykiss-milk",
            box_type: "melted_reset",
            condition_grade: "melted_reset",
            condition_label: "Melted & Re-set",
            expiry_date: inDays(18),
            price: 25000,
            original_value: 65000,
            description: "Premium Japanese cocoa-dusted melt-in-mouth truffles. Misshapen cubes from temperature fluctuation.",
            defect_notes: "Meltykiss winter-limited edition truffles. Cubes slightly softened in transit and re-set; decadent melt-in-mouth cocoa richness 100% preserved.",
            image_url: "assets/img/snacks/meltykiss_box.jpg",
            available_qty: 8,
            category_name: "Chocolates & Sweets",
            store_name: "Siêu thị Genshai – Bình Thạnh Hub",
            district: "Bình Thạnh District",
            store_address: "215 Điện Biên Phủ, Phường 15, Bình Thạnh (Near Hồng Bàng & Văn Lang)",
            store_phone: "028 3514 6622"
        },
        {
            id: 6,
            bakery_id: 2,
            category_id: 5,
            name: "Lotte Choco Pie Original Marshmallow (Rich Pack)",
            slug: "lotte-choco-pie-6",
            box_type: "dented_box",
            condition_grade: "dented_box",
            condition_label: "Dented Packaging",
            expiry_date: inDays(13),
            price: 16000,
            original_value: 42000,
            description: "Soft chocolate-coated sponge cakes with fluffy marshmallow filling. Outer gift box slightly crushed on edges.",
            defect_notes: "Outer package shows light folding and corner crease. The inner pie with rich marshmallow and chocolate coating is 100% airtight and fresh.",
            image_url: "assets/img/snacks/choco_pie_dented.jpg",
            available_qty: 9,
            category_name: "Packaged Breads & Buns",
            store_name: "Hashiko Mart – Ung Văn Khiêm Hub",
            district: "Bình Thạnh District",
            store_address: "82 Ung Văn Khiêm, Phường 25, Bình Thạnh (Near UTH & FTU2)",
            store_phone: "028 3899 4455"
        },
        {
            id: 7,
            bakery_id: 3,
            category_id: 1,
            name: "Crispy Layered Cocoa & Vanilla Cream Wafers (12s)",
            slug: "hokkaido-cheese-wafers",
            box_type: "crumbled_biscuits",
            condition_grade: "crumbled_biscuits",
            condition_label: "Crumbled / Broken",
            expiry_date: inDays(19),
            price: 20000,
            original_value: 55000,
            description: "Fragrant wafer layers with rich cocoa and cream filling. Wafers cracked into bite-sized pieces.",
            defect_notes: "Square multi-layer cream wafers cracked and split during carton unpacking. Rich cocoa and milk cream layers are completely crisp and fragrant.",
            image_url: "assets/img/snacks/hokkaido_cheese_wafers.jpg",
            available_qty: 4,
            category_name: "Biscuits & Cookies",
            store_name: "Siêu thị Genshai – Bình Thạnh Hub",
            district: "Bình Thạnh District",
            store_address: "215 Điện Biên Phủ, Phường 15, Bình Thạnh (Near Hồng Bàng & Văn Lang)",
            store_phone: "028 3514 6622"
        },
        {
            id: 8,
            bakery_id: 1,
            category_id: 3,
            name: "Nongshim Shin Red Super Spicy Ramyun (120g Pack)",
            slug: "nongshim-shin-snack",
            box_type: "near_expiry",
            condition_grade: "near_expiry",
            condition_label: "Near-Expiry (7–30d)",
            expiry_date: inDays(7),
            price: 9000,
            original_value: 25000,
            description: "Crunchy dry noodle snack with savory spicy seasoning. Approaching printed expiry date (9 days remaining).",
            defect_notes: "Factory sealed 120g packet in mint store-shelf condition. Discounted due to 9 days remaining before printed best-before date (above 7-day rule).",
            image_url: "assets/img/snacks/nongshim_crispy_noodles.jpg",
            available_qty: 15,
            category_name: "Chips & Savory Snacks",
            store_name: "Siêu thị Luxy – Điện Biên Phủ Hub",
            district: "Bình Thạnh District",
            store_address: "475A Điện Biên Phủ, Phường 25, Bình Thạnh (Near HUTECH & UEF)",
            store_phone: "028 3512 0789"
        },
        {
            id: 9,
            bakery_id: 2,
            category_id: 1,
            name: "Lotte Pepero Chocolate & Crushed Almond Sticks (3-Pack)",
            slug: "pepero-almond-cookie",
            box_type: "dented_box",
            condition_grade: "dented_box",
            condition_label: "Dented Packaging",
            expiry_date: inDays(14),
            price: 17000,
            original_value: 45000,
            description: "Crunchy biscuit sticks dipped in rich chocolate with crushed roasted almond bits. Carton bundle dented.",
            defect_notes: "Multipack carton has a squashed corner from shelf stacking. Foil wrappers inside are intact; rich chocolate and roasted almonds are pristine.",
            image_url: "assets/img/snacks/pepero_almond_dented.jpg",
            available_qty: 8,
            category_name: "Biscuits & Cookies",
            store_name: "Hashiko Mart – Ung Văn Khiêm Hub",
            district: "Bình Thạnh District",
            store_address: "82 Ung Văn Khiêm, Phường 25, Bình Thạnh (Near UTH & FTU2)",
            store_phone: "028 3899 4455"
        },
        {
            id: 10,
            bakery_id: 3,
            category_id: 3,
            name: "C-Weed Organic Mini Roasted Seaweed Snack (Bulgogi Flavor)",
            slug: "taokaenoi-big-roll",
            box_type: "near_expiry",
            condition_grade: "near_expiry",
            condition_label: "Near-Expiry (7–30d)",
            expiry_date: inDays(10),
            price: 10000,
            original_value: 28000,
            description: "Seasoned crispy roasted seaweed snack. Clean shelf condition, 12 days left before printed date.",
            defect_notes: "Certified organic Korean rock sweet seaweed roasted with bulgogi seasoning. Foil sealed pouch with 12 days left before printed date.",
            image_url: "assets/img/snacks/seaweed_bulgogi_pack.jpg",
            available_qty: 10,
            category_name: "Chips & Savory Snacks",
            store_name: "Siêu thị Genshai – Bình Thạnh Hub",
            district: "Bình Thạnh District",
            store_address: "215 Điện Biên Phủ, Phường 15, Bình Thạnh (Near Hồng Bàng & Văn Lang)",
            store_phone: "028 3514 6622"
        }
    ],

    pickupSlots: [
        { id: 1, bakery_id: 1, date: "Today", timeRange: "11:00 - 14:00", spots: 28 },
        { id: 2, bakery_id: 1, date: "Today", timeRange: "17:00 - 21:00", spots: 35 },
        { id: 3, bakery_id: 1, date: "Tomorrow", timeRange: "11:00 - 14:00", spots: 30 },
        { id: 4, bakery_id: 1, date: "Tomorrow", timeRange: "17:00 - 21:00", spots: 40 },
        { id: 5, bakery_id: 2, date: "Today", timeRange: "11:00 - 14:00", spots: 25 },
        { id: 6, bakery_id: 2, date: "Today", timeRange: "17:00 - 21:00", spots: 38 },
        { id: 7, bakery_id: 2, date: "Tomorrow", timeRange: "11:00 - 14:00", spots: 30 },
        { id: 8, bakery_id: 2, date: "Tomorrow", timeRange: "17:00 - 21:00", spots: 40 },
        { id: 9, bakery_id: 3, date: "Today", timeRange: "11:00 - 14:00", spots: 20 },
        { id: 10, bakery_id: 3, date: "Today", timeRange: "17:00 - 21:00", spots: 32 },
        { id: 11, bakery_id: 3, date: "Tomorrow", timeRange: "11:00 - 14:00", spots: 30 },
        { id: 12, bakery_id: 3, date: "Tomorrow", timeRange: "17:00 - 21:00", spots: 35 }
    ],

    reviews: [
        {
            id: 1,
            customer_name: "Zin Thu Hein Htet",
            rating: 5,
            comment: "Picked up at Siêu thị Genshai near Hồng Bàng. Inspected the KitKat box right at the counter — chocolate had melted and set again just as described in the photo, but taste was 100% crispy and delicious! Saved 63%.",
            date: "Yesterday",
            snack_name: "Nestle KitKat Chunky Milk Chocolate",
            store_name: "Siêu thị Genshai – Bình Thạnh Hub"
        },
        {
            id: 2,
            customer_name: "Minh Anh (HUTECH Student)",
            rating: 5,
            comment: "Reserved 2 packs of Pocky Strawberry at Siêu thị Luxy on Điện Biên Phủ. Dented corner on outer box was clearly photographed, foil sealed bag inside was airtight and super crisp. Paid via VietQR in 5 seconds with zero shipping fee!",
            date: "2 days ago",
            snack_name: "Glico Pocky Strawberry Biscuit Sticks",
            store_name: "Siêu thị Luxy – Điện Biên Phủ Hub"
        },
        {
            id: 3,
            customer_name: "Hoang Nam (UEF Student)",
            rating: 5,
            comment: "Grabbed crumbled Oreos from Hashiko Mart on Ung Văn Khiêm right after class. Loved that I could check the condition at the store counter before taking it home. No delivery wait at all.",
            date: "3 days ago",
            snack_name: "Oreo Vanilla Creme Cookies",
            store_name: "Hashiko Mart – Ung Văn Khiêm Hub"
        }
    ]
};

window.NOMRENOM_DATA = NOMRENOM_DATA;
