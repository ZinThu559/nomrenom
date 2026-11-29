# NomReNom – Food Rescue Marketplace Power BI Project

## 📊 Dataset Overview
This dataset represents the pilot operations of **NomReNom** — an innovative university-focused surplus and imperfect snack rescue marketplace operating across partner supermarket hubs in **Bình Thạnh District, Ho Chi Minh City, Vietnam**.

- **Time Horizon:** July 1, 2026 – November 28, 2026 (5 months of transactional growth)
- **Total Orders:** 2,190 rescue orders
- **Customer Base:** 120 university students & local rescuers across 6 universities
- **Partner Hubs:** 5 retail hubs in Bình Thạnh (Luxy, Hashiko, Genshai, Co.op Food, GS25)
- **Product Catalog:** 16 food & snack items across 5 categories with real-world Vietnamese pricing (VND)
- **Sustainability Metrics:** Direct tracking of **Food Waste Diverted (kg)** and **CO₂ Equivalent Prevented (kg)**

---

## 🗂️ Files Included

| File Name | Role | Rows | Description |
| :--- | :--- | :--- | :--- |
| **`Fact_Orders.csv`** | Fact Table | 2,190 | Detailed order transactions, pricing, quantity, store payouts, waste metrics, and ratings |
| **`Dim_Customers.csv`** | Dimension | 120 | Rescuer demographics, university affiliation (HUTECH, UEF, UTH, etc.), segments |
| **`Dim_Products.csv`** | Dimension | 16 | Food items, categories, brands, rescue reasons (dented box, near-date), unit weights |
| **`Dim_Stores.csv`** | Dimension | 5 | Supermarket hubs in Bình Thạnh, addresses, GPS coordinates, commission rates |
| **`Dim_Date.csv`** | Dimension | 183 | Complete calendar table with academic periods (exams, semester starts) for Time Intelligence |
| **`NomReNom_Consolidated_Flat.csv`** | Flat / Denormalized | 2,190 | Single-table version ready for immediate drag-and-drop without joining tables |

---

## 📐 Star Schema Data Model Relationships

Connect the tables in Power BI Desktop's **Model View** with 1-to-Many (`1:*`) single-direction relationships:

```
          +-----------------------+
          |      Dim_Date         |
          |  (Date [1] -> [*])    |
          +-----------+-----------+
                      |
                      v OrderDate
+------------------+  |  +------------------+
|  Dim_Customers   |  |  |   Dim_Stores     |
| (CustomerID) [1] |  |  |  (StoreID) [1]   |
+--------+---------+  |  +--------+---------+
         |            |           |
         | CustomerID | StoreID   |
         v            v           v
    +--------------------------------+
    |          Fact_Orders           |
    +--------------------------------+
                      ^
                      | ProductID
         +------------+-----------+
         |      Dim_Products      |
         |    (ProductID) [1]     |
         +------------------------+
```

---

## 🧮 Ready-to-Use DAX Measures

Create a dedicated table named `_Measures` in Power BI and paste these formulas:

### 1. Core Financial & Volume KPIs
```dax
Total Orders = 
COUNTROWS(Fact_Orders)

Total Net Revenue (VND) = 
SUM(Fact_Orders[TotalNetRevenueVND])

Gross Merchandise Value (VND) = 
SUM(Fact_Orders[TotalGrossVND])

Total Student Savings (VND) = 
SUM(Fact_Orders[TotalSavingsVND])

Average Discount % = 
DIVIDE([Total Student Savings (VND)], [Gross Merchandise Value (VND)], 0)

Average Order Value (VND) = 
DIVIDE([Total Net Revenue (VND)], [Total Orders], 0)
```

### 2. Profitability & Business Model
```dax
Platform Commission Income (VND) = 
SUM(Fact_Orders[PlatformCommissionVND])

Store Partner Payout (VND) = 
SUM(Fact_Orders[StorePayoutVND])

Effective Commission % = 
DIVIDE([Platform Commission Income (VND)], [Total Net Revenue (VND)], 0)
```

### 3. Sustainability & Environmental Impact (ESG)
```dax
Food Waste Diverted (kg) = 
SUM(Fact_Orders[FoodWasteSavedKg])

Food Waste Diverted (Tonnes) = 
DIVIDE([FoodWasteSavedKg], 1000, 0)

CO2 Emissions Prevented (kg) = 
SUM(Fact_Orders[CO2OffsetKg])
```

### 4. Operations & Customer Experience
```dax
Completed Orders = 
CALCULATE([Total Orders], Fact_Orders[OrderStatus] = "Completed & Picked Up")

Fulfillment Rate % = 
DIVIDE([Completed Orders], [Total Orders], 0)

Average Customer Rating = 
AVERAGE(Fact_Orders[CustomerRating])

Active Rescuers Count = 
DISTINCTCOUNT(Fact_Orders[CustomerID])
```

### 5. Time Intelligence & Growth
```dax
Revenue Prior Month = 
CALCULATE([Total Net Revenue (VND)], DATEADD(Dim_Date[Date], -1, MONTH))

MoM Revenue Growth % = 
DIVIDE(
    [Total Net Revenue (VND)] - [Revenue Prior Month],
    [Revenue Prior Month],
    0
)
```

---

## 🖥️ Suggested 4-Page Dashboard Layout

### 📌 Page 1: Executive Performance & Financial Summary
- **Top Cards:** Total Revenue (VND) | Total Student Savings | Food Waste Saved (kg) | Total Orders
- **Visual 1 (Area / Line Chart):** Daily & Monthly Revenue Trend (Showing surge in Oct-Nov exam season)
- **Visual 2 (Donut Chart):** Revenue by Category (`Confectionery`, `Chocolates`, `Instant Noodles`, `Dairy`, `Chips`)
- **Visual 3 (Bar Chart):** Revenue by Payment Method (`VietQR`, `MoMo`, `ZaloPay`, `Cash`)
- **Visual 4 (Table / Matrix):** Monthly summary: Orders, GMV, Discount %, Platform Income

### 📌 Page 2: Partner Store & Hub Intelligence
- **Visual 1 (Map Visual):** Bubble map of Bình Thạnh stores sized by Total Revenue using `Dim_Stores[Latitude]` & `Longitude`
- **Visual 2 (Horizontal Bar Chart):** Store Performance ranking (Luxy vs Hashiko vs Genshai vs Co.op Food vs GS25)
- **Visual 3 (Clustered Column Chart):** Order volume by Pickup Time Slot (`Evening Rush`, `Lunch Break`, `Afternoon`, `Morning`)
- **Slicers:** Store Selector, District, Month/Quarter

### 📌 Page 3: Environmental & Social Impact (ESG / Waste Rescue)
- **Top Cards:** Total Waste Diverted (kg) | CO₂ Prevented (kg) | Average Discount % (~49%)
- **Visual 1 (Treemap):** Food Waste Diverted (kg) by Product Category & Brand
- **Visual 2 (Bar Chart):** Top 10 Rescued Snack Items by Quantity
- **Visual 3 (Pie Chart):** Rescue Reason Breakdown (`Near Best-Before`, `Dented Outer Box`, `Discontinued Promo Packaging`, `Carton Overstock`)
- **Visual 4 (Gauge Visual):** Progress towards 2,000 kg Waste Rescued Milestone

### 📌 Page 4: University & Student Rescuer Analytics
- **Top Cards:** Total Active Students | Top University | Avg Order Rating (⭐ 4.6+)
- **Visual 1 (Column Chart):** Orders & Revenue by University (`HUTECH`, `UEF`, `UTH`, `FTU2`, `Văn Lang`, `Hồng Bàng`)
- **Visual 2 (Donut Chart):** Customer Segment Distribution (`VIP Rescuer`, `Weekly Rescuer`, `Budget Hunter`, `Occasional`)
- **Visual 3 (Scatter Plot):** Student Savings vs Frequency of Orders
- **Visual 4 (Table):** Top 10 Loyal Rescuers with total snacks rescued & VND saved

---

## 🚀 How to Load into Power BI Desktop

1. Open **Power BI Desktop**.
2. Click **Get Data** ➔ **Text/CSV**.
3. Select any of the files in `C:\xampp\htdocs\nomrenom\power_bi_dataset\`:
   - For complete dimensional modeling: Load `Fact_Orders.csv`, `Dim_Customers.csv`, `Dim_Products.csv`, `Dim_Stores.csv`, and `Dim_Date.csv`.
   - For instant quick exploration: Load `NomReNom_Consolidated_Flat.csv`.
4. Click **Transform Data** (or **Load** directly).
5. Switch to **Model View** and confirm relationships are connected via IDs.
6. Create your DAX measures and build your dashboard!
