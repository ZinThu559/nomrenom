# NomReNom - Live Google Sheets Sync Daemon
$ErrorActionPreference = "Continue"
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

Write-Host "NomReNom Live Google Sheets Sync Daemon started." -ForegroundColor Green

$seenOrders = @{}
$nextOrderRow = 2
$seenWaitlist = @{}
$seenWaitlistPhones = @{}
$waitlistCount = 0
$seenCustomers = @{}
$seenFeedback = @{}

try {
    $existingOrders = (gsheets readonly read $sheetId "Orders!A2:A500" 2>$null) -split "`n"
    foreach ($line in $existingOrders) {
        $code = $line.Trim()
        if ($code) {
            $seenOrders[$code] = $true
            $nextOrderRow++
        }
    }
    $existingWRows = (gsheets readonly read $sheetId "Waitlist!A2:E500" 2>$null) -split "`n"
    foreach ($line in $existingWRows) {
        if (-not $line.Trim()) { continue }
        $cols = $line -split "`t"
        $waitlistCount++
        if ($cols.Length -ge 4) {
            $ph = ($cols[2] -replace '\D', '')
            $em = $cols[3].Trim().ToLower()
            if ($em) { $seenWaitlist[$em] = $true }
            if ($ph) { $seenWaitlistPhones[$ph] = $true }
        }
    }
    $existingC = (gsheets readonly read $sheetId "Customers!C2:C500" 2>$null) -split "`n"
    foreach ($line in $existingC) {
        $em = $line.Trim().ToLower()
        if ($em) { $seenCustomers[$em] = $true }
    }
    $existingF = (gsheets readonly read $sheetId "Feedback!A2:A500" 2>$null) -split "`n"
    foreach ($line in $existingF) {
        $fid = $line.Trim()
        if ($fid) { $seenFeedback[$fid] = $true }
    }
} catch {}

while ($true) {
    try {
        # 1. Sync Orders (Supabase -> Google Sheets using direct write to preserve L2:L500 dropdowns)
        $orders = Invoke-RestMethod -Uri "$supabaseUrl/rest/v1/reservations?select=*&order=created_at.asc" -Headers $headers -Method Get
        $dbPayStatus = @{}
        $dbOrderStatus = @{}
        foreach ($o in $orders) {
            $code = $o.reservation_code
            if ($code) {
                $dbPayStatus[$code] = if ($o.payment_status -in @("Paid", "Checking", "Unpaid")) { $o.payment_status } else { "Unpaid" }
                $dbOrderStatus[$code] = if ($o.reservation_status) { $o.reservation_status } else { "Reserved" }
            }
            if ($code -and (-not $seenOrders.ContainsKey($code))) {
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
                $payStatus = if ($o.payment_status -in @("Paid", "Checking", "Unpaid")) { $o.payment_status } else { "Unpaid" }
                # Final states set by staff in /admin are kept as-is.
                $status = if ($o.reservation_status -in @("Ready for pickup", "Picked up", "Cancelled")) { $o.reservation_status } elseif ($payStatus -eq "Paid") { "Received" } elseif ($payStatus -eq "Checking") { "Checking" } else { "Reserved" }
                $date = if ($o.created_at) { "'$($o.created_at.Substring(0, 16).Replace('T', ' '))" } else { "'" + (Get-Date).ToString("yyyy-MM-dd HH:mm") }

                $row = "$code,$name,$email,$phone,$store,$slot,$items,$total,$payMethod,$status,$date,$payStatus"
                $targetRange = "Orders!A${nextOrderRow}:L${nextOrderRow}"
                gsheets mutate write $sheetId $targetRange $row | Out-Null
                $nextOrderRow++
                $seenOrders[$code] = $true
                Write-Host "[LIVE] Wrote New Order to Google Sheets ($targetRange): $code ($name)" -ForegroundColor Green
            }
        }

        # 1b. Two-Way Sync: Google Sheets Payment Status (Col L: Unpaid / Checking / Paid) -> Supabase & Col J Status
        $sheetOrderRows = (gsheets readonly read $sheetId "Orders!A2:L200" 2>$null) -split "`n"
        $rowNum = 2
        foreach ($rowLine in $sheetOrderRows) {
            if (-not $rowLine.Trim()) { $rowNum++; continue }
            $cols = $rowLine -split "`t"
            if ($cols.Length -ge 12) {
                $sCode = $cols[0].Trim()
                $sStatus = $cols[9].Trim()
                $sPayStatus = $cols[11].Trim()
                if ($sCode -and ($sPayStatus -in @("Paid", "Checking", "Unpaid"))) {
                    # "Ready for pickup", "Picked up" and "Cancelled" are set by staff in /admin: never overwrite them.
                    $finalStatus = if ($dbOrderStatus.ContainsKey($sCode) -and ($dbOrderStatus[$sCode] -in @("Ready for pickup", "Picked up", "Cancelled"))) { $dbOrderStatus[$sCode] } else { $null }
                    $expectedStatus = if ($finalStatus) { $finalStatus } elseif ($sPayStatus -eq "Paid") { "Received" } elseif ($sPayStatus -eq "Checking") { "Checking" } else { "Reserved" }
                    if ($finalStatus -and $dbPayStatus.ContainsKey($sCode)) { $sPayStatus = $dbPayStatus[$sCode] }

                    if ($dbPayStatus.ContainsKey($sCode) -and ($dbPayStatus[$sCode] -ne $sPayStatus -or $dbOrderStatus[$sCode] -ne $expectedStatus)) {
                        $patchHeaders = @{
                            "apikey" = $supabaseKey
                            "Authorization" = "Bearer $supabaseKey"
                            "Content-Type" = "application/json"
                            "Prefer" = "return=minimal"
                        }
                        $patchBody = @{ payment_status = $sPayStatus; reservation_status = $expectedStatus } | ConvertTo-Json -Compress
                        $encodedCode = [uri]::EscapeDataString($sCode)
                        Invoke-RestMethod -Uri "$supabaseUrl/rest/v1/reservations?reservation_code=eq.$encodedCode" -Headers $patchHeaders -Method Patch -Body $patchBody | Out-Null
                        $dbPayStatus[$sCode] = $sPayStatus
                        $dbOrderStatus[$sCode] = $expectedStatus
                        Write-Host "[LIVE] Synced to Supabase: $sCode -> $sPayStatus / $expectedStatus" -ForegroundColor Cyan
                    }

                    if ($sStatus -ne $expectedStatus) {
                        gsheets mutate write $sheetId "Orders!J${rowNum}" $expectedStatus | Out-Null
                        Write-Host "[LIVE] Updated Google Sheet Status (J${rowNum}): $sCode -> $expectedStatus" -ForegroundColor Cyan
                    }
                }
            }
            $rowNum++
        }

        # 2. Sync Waitlist (Supabase -> Google Sheets using direct write to preserve clean formatting)
        $waitlist = Invoke-RestMethod -Uri "$supabaseUrl/rest/v1/waitlist?select=*&order=created_at.asc" -Headers $headers -Method Get
        $dbWaitlistEmails = @{}
        $dbWaitlistPhones = @{}
        foreach ($w in $waitlist) {
            $email = if ($w.email) { $w.email.Trim().ToLower() } else { "" }
            $phoneDigits = if ($w.phone) { ($w.phone -replace '\D', '') } else { "" }
            if ($email) { $dbWaitlistEmails[$email] = $true }
            if ($phoneDigits) { $dbWaitlistPhones[$phoneDigits] = $true }
            $alreadySeen = ($email -and $seenWaitlist.ContainsKey($email)) -or ($phoneDigits -and $seenWaitlistPhones.ContainsKey($phoneDigits))
            if ($email -and (-not $alreadySeen)) {
                $waitlistCount++
                $nextWlRow = $waitlistCount + 1
                $name = if ($w.name) { $w.name.Replace(',', ' ') } elseif ($w.full_name) { $w.full_name.Replace(',', ' ') } else { "Student" }
                $phone = if ($w.phone) { 
                    if ($w.phone.StartsWith('0')) { "'$($w.phone)" } else { $w.phone }
                } else { "N/A" }
                $date = if ($w.created_at) { "'$($w.created_at.Substring(0, 16).Replace('T', ' '))" } else { "'" + (Get-Date).ToString("yyyy-MM-dd HH:mm") }

                $row = "$waitlistCount,$name,$phone,$email,$date"
                gsheets mutate write $sheetId "Waitlist!A${nextWlRow}:E${nextWlRow}" $row | Out-Null
                $seenWaitlist[$email] = $true
                if ($phoneDigits) { $seenWaitlistPhones[$phoneDigits] = $true }
                Write-Host "[LIVE] Wrote New Waitlist to Google Sheets (Row $nextWlRow): #$waitlistCount $name ($email)" -ForegroundColor Green
            }
        }

        # 2b. Two-Way Sync: Manual Google Sheets Waitlist Additions -> Supabase
        $sheetWlRows = (gsheets readonly read $sheetId "Waitlist!A2:E500" 2>$null) -split "`n"
        foreach ($wlLine in $sheetWlRows) {
            if (-not $wlLine.Trim()) { continue }
            $cols = $wlLine -split "`t"
            if ($cols.Length -ge 4) {
                $sName = $cols[1].Trim()
                $sPhone = $cols[2].Trim()
                $sEmail = $cols[3].Trim().ToLower()
                $sPhoneDigits = ($sPhone -replace '\D', '')
                if ($sEmail -and $sEmail.Contains('@')) {
                    $inDb = $dbWaitlistEmails.ContainsKey($sEmail) -or ($sPhoneDigits -and $dbWaitlistPhones.ContainsKey($sPhoneDigits))
                    if (-not $inDb) {
                        $postHeaders = @{
                            "apikey" = $supabaseKey
                            "Authorization" = "Bearer $supabaseKey"
                            "Content-Type" = "application/json"
                            "Prefer" = "return=minimal"
                        }
                        $postBody = @{
                            name = if ($sName) { $sName } else { "Student" }
                            full_name = if ($sName) { $sName } else { "Student" }
                            phone = $sPhone
                            email = $sEmail
                        } | ConvertTo-Json -Compress
                        Invoke-RestMethod -Uri "$supabaseUrl/rest/v1/waitlist" -Headers $postHeaders -Method Post -Body $postBody | Out-Null
                        $dbWaitlistEmails[$sEmail] = $true
                        $seenWaitlist[$sEmail] = $true
                        if ($sPhoneDigits) { $dbWaitlistPhones[$sPhoneDigits] = $true; $seenWaitlistPhones[$sPhoneDigits] = $true }
                        $waitlistCount++
                        Write-Host "[LIVE] Synced New Google Sheet Waitlist Row to Supabase: $sName ($sEmail)" -ForegroundColor Cyan
                    }
                }
            }
        }

        # 3. Sync Customers / Registered Users
        $users = Invoke-RestMethod -Uri "$supabaseUrl/rest/v1/users?select=*&order=id.asc" -Headers $headers -Method Get
        foreach ($u in $users) {
            $email = if ($u.email) { $u.email.Trim().ToLower() } else { "" }
            if ($email -and (-not $seenCustomers.ContainsKey($email))) {
                $id = $u.id
                $name = if ($u.full_name) { $u.full_name.Replace(',', ' ') } else { "Customer" }
                $phone = if ($u.phone) { 
                    if ($u.phone.StartsWith('0')) { "'$($u.phone)" } else { $u.phone }
                } else { "N/A" }
                $hub = if ($u.preferred_hub) { $u.preferred_hub.Replace(',', ' ') } else { "Bình Thạnh Store" }
                $role = if ($u.role) { $u.role } else { "customer" }
                $date = if ($u.created_at) { "'$($u.created_at.Substring(0, 16).Replace('T', ' '))" } else { "'" + (Get-Date).ToString("yyyy-MM-dd HH:mm") }

                $row = "$id,$name,$email,$phone,$hub,$role,$date"
                gsheets mutate append $sheetId "Customers" $row | Out-Null
                $seenCustomers[$email] = $true
                Write-Host "[LIVE] Appended New Customer to Google Sheets: $name ($email)" -ForegroundColor Green
            }
        }

        # 4. Sync Feedback / Reviews
        $feedbacks = Invoke-RestMethod -Uri "$supabaseUrl/rest/v1/feedback?select=*&order=id.asc" -Headers $headers -Method Get
        foreach ($f in $feedbacks) {
            $fid = [string]$f.id
            if ($fid -and (-not $seenFeedback.ContainsKey($fid))) {
                $cname = if ($f.customer_name) { $f.customer_name.Replace(',', ' ') } else { "Student" }
                $rating = if ($f.rating) { $f.rating } else { 5 }
                $comment = if ($f.comment) { $f.comment.Replace(',', ' ').Replace("`n", ' ').Replace("`r", '') } else { "" }
                $date = if ($f.created_at) { "'$($f.created_at.Substring(0, 16).Replace('T', ' '))" } else { "'" + (Get-Date).ToString("yyyy-MM-dd HH:mm") }

                $row = "$fid,$cname,$rating,$comment,$date"
                gsheets mutate append $sheetId "Feedback" $row | Out-Null
                $seenFeedback[$fid] = $true
                Write-Host "[LIVE] Appended New Feedback to Google Sheets: #$fid ($cname)" -ForegroundColor Green
            }
        }
    } catch {}

    Start-Sleep -Seconds 3
}
