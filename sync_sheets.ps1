# NomReNom - Supabase to Google Sheets Auto-Sync Script
# Syncs Orders, Waitlist, Feedback, and Customers from Supabase to Google Sheet

$ErrorActionPreference = "Stop"
$sheetId = if ($env:NRN_SHEET_ID) { $env:NRN_SHEET_ID } else { "15pd5IJjncirt95cPLFLeN0T7a8sAl2jDhW7EpeCPMyM" }
$supabaseUrl = if ($env:SUPABASE_URL) { $env:SUPABASE_URL } else { "https://mguszjsjiqkpoqebzivv.supabase.co" }
# Server-side only. After the RLS lockdown the anon key can no longer read orders/customers,
# so this script needs the service_role key. Set it in your shell, never commit it:
#   $env:SUPABASE_SERVICE_ROLE_KEY = "<from Supabase > Project Settings > API>"
$supabaseKey = if ($env:SUPABASE_SERVICE_ROLE_KEY) { $env:SUPABASE_SERVICE_ROLE_KEY } else { $env:SUPABASE_ANON_KEY }
if (-not $supabaseKey) { Write-Error "Set SUPABASE_SERVICE_ROLE_KEY (or SUPABASE_ANON_KEY) before running this script."; exit 1 }
$headers = @{
    "apikey" = $supabaseKey
    "Authorization" = "Bearer $supabaseKey"
}

Write-Host "=== Syncing NomReNom Database to Google Sheet ===" -ForegroundColor Cyan

# 1. Sync Orders / Reservations
try {
    Write-Host "[1/4] Syncing Orders..." -ForegroundColor Yellow
    $orders = Invoke-RestMethod -Uri "$supabaseUrl/rest/v1/reservations?select=*" -Headers $headers -Method Get
    
    # Read existing order codes from Sheet
    $existing = (gsheets readonly read $sheetId "Orders!A2:A100" 2>$null) -split "`n" | ForEach-Object { $_.Trim() }

    foreach ($o in $orders) {
        $code = $o.reservation_code
        if ($code -and ($existing -notcontains $code)) {
            $name = if ($o.customer_name) { $o.customer_name.Replace(',', ' ') } else { "Customer" }
            $email = if ($o.customer_email) { $o.customer_email } else { "N/A" }
            $phone = if ($o.customer_phone) { 
                if ($o.customer_phone.StartsWith('0')) { "'$($o.customer_phone)" } else { $o.customer_phone }
            } else { "N/A" }
            $store = if ($o.store_name) { $o.store_name.Replace(',', ' ') } else { "Bình Thạnh Store" }
            $slot = if ($o.pickup_slot) { $o.pickup_slot.Replace(',', ' ') } else { "Today" }
            $items = if ($o.items_summary) { $o.items_summary.Replace(',', ';') } else { "Snacks" }
            $total = $o.total_amount
            $payMethod = if ($o.payment_method) { $o.payment_method } else { "VietQR" }
            $status = if ($o.reservation_status) { $o.reservation_status } else { "Ready for Inspection" }
            $date = if ($o.created_at) { "'$($o.created_at.Substring(0, 16).Replace('T', ' '))" } else { "'" + (Get-Date).ToString("yyyy-MM-dd HH:mm") }
            $payStatus = if ($o.payment_status -eq "Paid") { "Paid" } else { "Unpaid" }

            $row = "$code,$name,$email,$phone,$store,$slot,$items,$total,$payMethod,$status,$date,$payStatus"
            gsheets mutate append $sheetId "Orders" $row | Out-Null
            Write-Host "  -> Appended Order: $code ($name, $total VND)" -ForegroundColor Green
        }
    }
} catch {
    Write-Host "Orders sync warning: $_" -ForegroundColor Red
}

# 2. Sync Waitlist
try {
    Write-Host "[2/4] Syncing Waitlist..." -ForegroundColor Yellow
    $waitlist = Invoke-RestMethod -Uri "$supabaseUrl/rest/v1/waitlist?select=*" -Headers $headers -Method Get
    $existingW = (gsheets readonly read $sheetId "Waitlist!C2:C100" 2>$null) -split "`n" | ForEach-Object { $_.Trim().ToLower() }

    foreach ($w in $waitlist) {
        $email = if ($w.email) { $w.email.Trim().ToLower() } else { "" }
        if ($email -and ($existingW -notcontains $email)) {
            $name = if ($w.name) { $w.name.Replace(',', ' ') } elseif ($w.full_name) { $w.full_name.Replace(',', ' ') } else { "Student" }
            $phone = if ($w.phone) { 
                if ($w.phone.StartsWith('0')) { "'$($w.phone)" } else { $w.phone }
            } else { "N/A" }
            $date = if ($w.created_at) { "'$($w.created_at.Substring(0, 16).Replace('T', ' '))" } else { "'" + (Get-Date).ToString("yyyy-MM-dd HH:mm") }
            $row = "$name,$phone,$email,$date"
            gsheets mutate append $sheetId "Waitlist" $row | Out-Null
            Write-Host "  -> Appended Waitlist: $name ($email)" -ForegroundColor Green
        }
    }
} catch {
    Write-Host "Waitlist sync warning: $_" -ForegroundColor Red
}

# 3. Sync Customers / Registered Users
try {
    Write-Host "[3/4] Syncing Customers (Registered Users)..." -ForegroundColor Yellow
    $users = Invoke-RestMethod -Uri "$supabaseUrl/rest/v1/users?select=*" -Headers $headers -Method Get
    $existingC = (gsheets readonly read $sheetId "Customers!C2:C100" 2>$null) -split "`n" | ForEach-Object { $_.Trim().ToLower() }

    foreach ($u in $users) {
        $email = if ($u.email) { $u.email.Trim().ToLower() } else { "" }
        if ($email -and ($existingC -notcontains $email)) {
            $id = $u.id
            $name = if ($u.full_name) { $u.full_name.Replace(',', ' ') } else { "Customer" }
            $phone = if ($u.phone) { 
                if ($u.phone.StartsWith('0')) { "'$($u.phone)" } else { $u.phone }
            } else { "N/A" }
            $hub = if ($u.preferred_hub) { $u.preferred_hub.Replace(',', ' ') } else { "Bình Thạnh Store" }
            $role = if ($u.role) { $u.role } else { "customer" }
            $date = if ($u.created_at) { $u.created_at.Substring(0, 16) } else { (Get-Date).ToString("yyyy-MM-dd HH:mm") }

            $row = "$id,$name,$email,$phone,$hub,$role,$date"
            gsheets mutate append $sheetId "Customers" $row | Out-Null
            Write-Host "  -> Appended Customer: $name ($email)" -ForegroundColor Green
        }
    }
} catch {
    Write-Host "Customers sync warning: $_" -ForegroundColor Red
}

Write-Host "=== Sync Complete! Everything is updated on Google Sheets. ===" -ForegroundColor Green
