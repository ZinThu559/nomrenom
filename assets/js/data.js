/**
 * NomReNom - Static Data Catalog
 * Near-expiry & Imperfect Snack Marketplace for Students
 * Store Counter Pickup Only • Zero Shipping
 */

const NOMRENOM_DATA = {
    // Bank-transfer details shown at checkout and on the payment page.
    bank: {
        name: 'BIDV',
        fullName: 'Bank for Investment and Development of Vietnam',
        code: 'bidv',      // VietQR bank code (deep links: ba=<account>@<code>)
        bin: '970418',     // NAPAS bank BIN (dynamic QR images)
        account: '8816577809',
        holder: 'ZIN THU HEIN HTET',
        qr: 'assets/img/vietqr-bidv.jpg'
    },

    // Banking apps that VietQR deep links can open (https://dl.vietqr.io/pay).
    // autofill: the app pre-fills account, amount and content; others just open and the customer pastes.
    bankApps: [
        { id: 'bidv', name: 'BIDV SmartBanking', short: 'BIDV', autofill: true },
        { id: 'mb', name: 'MB Bank', short: 'MB', autofill: true },
        { id: 'icb', name: 'VietinBank iPay', short: 'VietinBank', autofill: true },
        { id: 'acb', name: 'ACB ONE', short: 'ACB', autofill: true },
        { id: 'ocb', name: 'OCB OMNI', short: 'OCB', autofill: true },
        { id: 'vcb', name: 'VCB Digibank', short: 'Vietcombank', autofill: false },
        { id: 'tcb', name: 'Techcombank Mobile', short: 'Techcombank', autofill: false },
        { id: 'vba', name: 'Agribank Plus', short: 'Agribank', autofill: false },
        { id: 'vpb', name: 'VPBank NEO', short: 'VPBank', autofill: false },
        { id: 'tpb', name: 'TPBank Mobile', short: 'TPBank', autofill: false },
        { id: 'cake', name: 'Cake by VPBank', short: 'Cake', autofill: false },
        { id: 'timo', name: 'Timo', short: 'Timo', autofill: false }
    ],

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
            description: "Imported chocolates and truffles with melted texture or unsealed outer cartons. Rich in flavor and 100% safe.",
            icon: "bi-heart-fill"
        },
        {
            id: 3,
            name: "Cheese & Dairy",
            slug: "cheese-dairy",
            description: "Near-expiry spreadable cheeses and chilled dairy favorites at deep student discounts.",
            icon: "bi-cup-straw"
        },
        {
            id: 4,
            name: "Imported Asian Snacks",
            slug: "imported-asian-snacks",
            description: "Japanese gummies and Korean biscuit sticks approaching best-before date or with dented boxes.",
            icon: "bi-globe-asia-australia"
        },
        {
            id: 5,
            name: "Packaged Cakes & Breads",
            slug: "packaged-pastries",
            description: "Individually sealed assorted mini cakes, sponge rolls, and pastries at half price.",
            icon: "bi-basket2-fill"
        },
        {
            id: 6,
            name: "Milk & Beverages",
            slug: "drinks-beverages",
            description: "Near-expiry condensed milk, sterilized milk cans, and daily drinks at unbeatable prices.",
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
            category_id: 5,
            name: "Fresh Assorted Cakes – 20 Flavors",
            slug: "fresh-assorted-cakes-20-flavors",
            box_type: "near_expiry",
            condition_grade: "near_expiry",
            condition_label: "Near-Expiry Product",
            expiry_date: "2027-01-20",
            price: 69000,
            original_value: 120000,
            description: "Mix box of 20 individually sealed soft cakes, sponge rolls, cheese pocket breads, and pastries. Near-expiry clearance deal.",
            defect_notes: "Near-expiry product (Expiry date: January 20, 2027). Every individual mini cake inside is factory sealed, soft, and fresh.",
            image_url: "assets/img/snacks/fresh_assorted_cakes.jpg",
            available_qty: 10,
            category_name: "Packaged Cakes & Breads",
            store_name: "Siêu thị Luxy – Điện Biên Phủ Hub",
            district: "Bình Thạnh District",
            store_address: "475A Điện Biên Phủ, Phường 25, Bình Thạnh (Near HUTECH & UEF)",
            store_phone: "028 3512 0789"
        },
        {
            id: 2,
            bakery_id: 3,
            category_id: 2,
            name: "American Chocolate Mix – 500g",
            slug: "american-chocolate-mix-500g",
            box_type: "melted_reset",
            condition_grade: "melted_reset",
            condition_label: "Melted Product",
            expiry_date: "2028-05-25",
            price: 79000,
            original_value: 300000,
            description: "500g bag of assorted US fun-size chocolate bars (KitKat, Twix, Milky Way, Almond Joy, Snickers, Reese's). Softened/melted and re-set.",
            defect_notes: "Melted product (Expiry date: May 25, 2028). Bars softened in transit and re-solidified in cool storage; individual wrappers are 100% sealed and taste rich and delicious.",
            image_url: "assets/img/snacks/american_chocolate_mix.jpg",
            available_qty: 8,
            category_name: "Chocolates & Sweets",
            store_name: "Siêu thị Genshai – Bình Thạnh Hub",
            district: "Bình Thạnh District",
            store_address: "215 Điện Biên Phủ, Phường 15, Bình Thạnh (Near Hồng Bàng & Văn Lang)",
            store_phone: "028 3514 6622"
        },
        {
            id: 3,
            bakery_id: 2,
            category_id: 4,
            name: "Samyang Pretz Sticks",
            slug: "samyang-pretz-sticks",
            box_type: "dented_box",
            condition_grade: "dented_box",
            condition_label: "Dented Packaging",
            expiry_date: "2027-12-25",
            price: 25000,
            original_value: 40000,
            description: "Glico x Samyang Creamy Buldak Spicy Chicken flavored crispy Pretz biscuit sticks (41g). Outer cardboard box has minor dents.",
            defect_notes: "Dented packaging (Expiry date: December 25, 2027). Outer paper box has light shelf creases/dents; internal foil pack is factory sealed and crisp.",
            image_url: "assets/img/snacks/samyang_pretz_sticks.jpg",
            available_qty: 12,
            category_name: "Imported Asian Snacks",
            store_name: "Hashiko Mart – Ung Văn Khiêm Hub",
            district: "Bình Thạnh District",
            store_address: "82 Ung Văn Khiêm, Phường 25, Bình Thạnh (Near UTH & FTU2)",
            store_phone: "028 3899 4455"
        },
        {
            id: 4,
            bakery_id: 2,
            category_id: 4,
            name: "Japanese Pokémon Gummy Candy Combo",
            slug: "japanese-pokemon-gummy-candy-combo",
            box_type: "near_expiry",
            condition_grade: "near_expiry",
            condition_label: "Near-Expiry Product",
            expiry_date: "2026-12-28",
            price: 20000,
            original_value: 60000,
            description: "Combo of 2 Bandai Japan Pokémon Tsuri Gumi fishing gummy candy packs (soda & muscat grape flavor). Near-expiry deal.",
            defect_notes: "Near-expiry product (Expiry date: December 28, 2026). Factory sealed authentic Japanese packs in clean condition.",
            image_url: "assets/img/snacks/pokemon_gummy_combo.jpg",
            available_qty: 10,
            category_name: "Imported Asian Snacks",
            store_name: "Hashiko Mart – Ung Văn Khiêm Hub",
            district: "Bình Thạnh District",
            store_address: "82 Ung Văn Khiêm, Phường 25, Bình Thạnh (Near UTH & FTU2)",
            store_phone: "028 3899 4455"
        },
        {
            id: 5,
            bakery_id: 1,
            category_id: 3,
            name: "Président Cheese – 8 Slices",
            slug: "president-cheese-8-slices",
            box_type: "near_expiry",
            condition_grade: "near_expiry",
            condition_label: "Near-Expiry Product",
            expiry_date: "2026-12-22",
            price: 20000,
            original_value: 60000,
            description: "Président French creamy spreadable cheese (8 foil-wrapped portions, 120g) rich in calcium & vitamins A, B2, B12.",
            defect_notes: "Near-expiry product (Expiry date: December 22, 2026). Kept chilled in supermarket refrigeration; all 8 portions factory sealed.",
            image_url: "assets/img/snacks/president_cheese_8.jpg",
            available_qty: 9,
            category_name: "Cheese & Dairy",
            store_name: "Siêu thị Luxy – Điện Biên Phủ Hub",
            district: "Bình Thạnh District",
            store_address: "475A Điện Biên Phủ, Phường 25, Bình Thạnh (Near HUTECH & UEF)",
            store_phone: "028 3512 0789"
        },
        {
            id: 6,
            bakery_id: 3,
            category_id: 6,
            name: "Vinamilk Sweetened Condensed Milk – 1.284kg",
            slug: "vinamilk-sweetened-condensed-milk-1284kg",
            box_type: "near_expiry",
            condition_grade: "near_expiry",
            condition_label: "Near-Expiry Product",
            expiry_date: "2026-12-18",
            price: 19000,
            original_value: 50000,
            description: "Vinamilk Tài Lộc 1.284kg value carton of rich sweetened condensed creamer — ideal for iced milk coffee, smoothies, and desserts.",
            defect_notes: "Near-expiry product (Expiry date: December 18, 2026). Unopened factory-sealed Tetra Pak carton in clean condition.",
            image_url: "assets/img/snacks/vinamilk_condensed_milk.jpg",
            available_qty: 14,
            category_name: "Milk & Beverages",
            store_name: "Siêu thị Genshai – Bình Thạnh Hub",
            district: "Bình Thạnh District",
            store_address: "215 Điện Biên Phủ, Phường 15, Bình Thạnh (Near Hồng Bàng & Văn Lang)",
            store_phone: "028 3514 6622"
        },
        {
            id: 7,
            bakery_id: 2,
            category_id: 1,
            name: "Cookies – 400g",
            slug: "cookies-400g",
            box_type: "crumbled_biscuits",
            condition_grade: "crumbled_biscuits",
            condition_label: "Crumbled Product",
            expiry_date: "2027-05-18",
            price: 39000,
            original_value: 89000,
            description: "Thin & crispy buttery chocolate chip cookies (400g). Cookies broken/crumbled inside the tray during shipping — still super crunchy.",
            defect_notes: "Crumbled product (Expiry date: May 18, 2027). Cookies are broken into bite-sized pieces inside the sealed plastic tray; great with milk or ice cream.",
            image_url: "assets/img/snacks/cookies_400g.jpg",
            available_qty: 7,
            category_name: "Biscuits & Cookies",
            store_name: "Hashiko Mart – Ung Văn Khiêm Hub",
            district: "Bình Thạnh District",
            store_address: "82 Ung Văn Khiêm, Phường 25, Bình Thạnh (Near UTH & FTU2)",
            store_phone: "028 3899 4455"
        },
        {
            id: 8,
            bakery_id: 1,
            category_id: 6,
            name: "Thai Bear Brand Milk – 140ml",
            slug: "thai-bear-brand-milk-140ml",
            box_type: "near_expiry",
            condition_grade: "near_expiry",
            condition_label: "Near-Expiry Product",
            expiry_date: "2026-12-28",
            price: 9000,
            original_value: 20000,
            description: "Authentic Thai Nestlé Bear Brand High Calcium 100% Sterilized Milk (140ml can). Smooth, creamy taste at over 50% off.",
            defect_notes: "Near-expiry product (Expiry date: December 28, 2026). Factory-sealed sterilized can with original paper wrap.",
            image_url: "assets/img/snacks/thai_bear_brand_milk.jpg",
            available_qty: 20,
            category_name: "Milk & Beverages",
            store_name: "Siêu thị Luxy – Điện Biên Phủ Hub",
            district: "Bình Thạnh District",
            store_address: "475A Điện Biên Phủ, Phường 25, Bình Thạnh (Near HUTECH & UEF)",
            store_phone: "028 3512 0789"
        },
        {
            id: 9,
            bakery_id: 3,
            category_id: 2,
            name: "Melting Chocolate Candy – 35g",
            slug: "melting-chocolate-candy-35g",
            box_type: "unsealed_packaging",
            condition_grade: "unsealed_packaging",
            condition_label: "Unsealed Packaging",
            expiry_date: "2027-07-21",
            price: 10000,
            original_value: 30000,
            description: "Sedrea cocoa-dusted truffle-shaped melting chocolate candy (35g box). Outer paper flap is unsealed; all individual inner wrappers are sealed.",
            defect_notes: "Unsealed packaging (Expiry date: July 21, 2027). Outer paper box tab was opened, but every individual purple chocolate piece inside remains 100% factory sealed.",
            image_url: "assets/img/snacks/melting_chocolate_candy.jpg",
            available_qty: 15,
            category_name: "Chocolates & Sweets",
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

    // Sample reviews (each tagged "Sample" on the page) shown until 10 real reviews exist.
    // Real reviews come from verified pickups via the public_reviews() database function.
    sampleReviews: [
        { customer_name: "Minh Anh", school: "HUTECH", rating: 5,
          snack_name: "Fresh Assorted Cakes – 20 Flavors", store_name: "Siêu thị Luxy – Điện Biên Phủ Hub",
          comment: "Every mini cake was still individually sealed and soft. Best-before was in January, so plenty of time. Showed my code and was out in two minutes." },
        { customer_name: "Hoàng Nam", school: "UEF", rating: 4,
          snack_name: "Samyang Pretz Sticks", store_name: "Hashiko Mart – Ung Văn Khiêm Hub",
          comment: "Box corner was crushed exactly like the photo, sticks inside were fine. Took off a star because the evening pickup line was a bit slow." },
        { customer_name: "Thu Trang", school: "Văn Lang", rating: 5,
          snack_name: "American Chocolate Mix – 500g", store_name: "Siêu thị Genshai – Bình Thạnh Hub",
          comment: "Some bars had that white bloom from melting and re-setting, which the listing warned about. Tastes completely normal. 79k for a 500g mix is a steal." },
        { customer_name: "Quốc Bảo", school: "UTH", rating: 5,
          snack_name: "Thai Bear Brand Milk – 140ml", store_name: "Siêu thị Luxy – Điện Biên Phủ Hub",
          comment: "Bought a few cans for the dorm. Labels slightly scuffed, cans not dented. Paying by bank transfer and uploading the slip was quick." },
        { customer_name: "Linh Chi", school: "Hồng Bàng", rating: 4,
          snack_name: "Président Cheese – 8 Slices", store_name: "Siêu thị Luxy – Điện Biên Phủ Hub",
          comment: "Checked the date at the counter before paying — about a week left, as listed. Would love a smaller pack option." },
        { customer_name: "Đức Huy", school: "FTU2", rating: 5,
          snack_name: "Cookies – 400g", store_name: "Hashiko Mart – Ung Văn Khiêm Hub",
          comment: "A few cookies were broken, the rest perfect. For a study group it doesn't matter. Half the shelf price." },
        { customer_name: "Mai Phương", school: "HUTECH", rating: 3,
          snack_name: "Melting Chocolate Candy – 35g", store_name: "Siêu thị Genshai – Bình Thạnh Hub",
          comment: "Candy was fine but the store hadn't set my order aside yet, so I waited ten minutes. Staff were apologetic and sorted it." },
        { customer_name: "Gia Hân", school: "UEF", rating: 5,
          snack_name: "Japanese Pokémon Gummy Candy Combo", store_name: "Hashiko Mart – Ung Văn Khiêm Hub",
          comment: "Bought it as a gift. Outer box had a dent but the gummy packs were perfect. Cash on pickup was easy." }
    ]
};

window.NOMRENOM_DATA = NOMRENOM_DATA;
