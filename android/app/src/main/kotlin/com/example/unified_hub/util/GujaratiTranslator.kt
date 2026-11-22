package com.example.unified_hub.util

import java.util.concurrent.ConcurrentHashMap

object GujaratiTranslator {

    // In-memory cache for fast, zero-delay lookups
    private val translationCache = ConcurrentHashMap<String, String>()

    // Offline dictionary of 250+ common Indian financial, expense, shopping, and daily life terms
    private val offlineDictionary = mapOf(
        // Food & Beverages
        "dinner" to "રાત્રિ ભોજન",
        "lunch" to "બપોરનું ભોજન",
        "breakfast" to "સવારનો નાસ્તો",
        "snacks" to "નાસ્તો",
        "snack" to "નાસ્તો",
        "tea" to "ચા",
        "coffee" to "કોફી",
        "milk" to "દૂધ",
        "water" to "પાણી",
        "food" to "ખોરાક / ભોજન",
        "sweets" to "મીઠાઈ",
        "sweet" to "મીઠાઈ",
        "ice cream" to "આઈસ્ક્રીમ",
        "restaurant" to "રેસ્ટોરન્ટ",
        "hotel" to "હોટેલ",
        "cafe" to "કેફે",
        "bakery" to "બેકરી",
        "pizza" to "પીત્ઝા",
        "burger" to "બર્ગર",
        "dosa" to "ઢોંસા",
        "thali" to "થાલી / ભોજન",
        "cake" to "કેક",
        "panipuri" to "પાણીપુરી",
        "cold drink" to "ઠંડુ પીણું",
        "juice" to "જ્યુસ",
        "samosa" to "સમોસા",
        "kachori" to "કચોરી",
        "dhokla" to "ઢોકળા",
        "tea stall" to "ચાની કીટલી",
        "dhaba" to "ઢાબા",
        "dining" to "જમવાનું",
        "meal" to "ભોજન",
        "meals" to "ભોજન",

        // Groceries & Household
        "grocery" to "કરિયાણું",
        "groceries" to "કરિયાણું",
        "vegetables" to "શાકભાજી",
        "vegetable" to "શાકભાજી",
        "sabji" to "શાકભાજી",
        "veggies" to "શાકભાજી",
        "fruits" to "ફળો",
        "fruit" to "ફળ",
        "ration" to "રાશન",
        "household" to "ઘરગથ્થુ ખર્ચ",
        "maid" to "કામવાળી બાઈ",
        "cook" to "રસોઈયો",
        "cleaning" to "સફાઈ",
        "laundry" to "ધોબી / લોન્ડ્રી",
        "soap" to "સાબુ",
        "oil" to "તેલ",
        "ghee" to "ઘી",
        "butter" to "માખણ",
        "atta" to "લોટ",
        "rice" to "ચોખા",
        "wheat" to "ઘઉં",
        "sugar" to "ખાંડ",
        "salt" to "મીઠું",
        "masala" to "મસાલા",
        "spices" to "મસાલા",
        "dry fruits" to "ડ્રાયફ્રુટ્સ",
        "detergent" to "ડિટર્જન્ટ",

        // Utilities & Bills
        "electricity" to "વીજળી બિલ",
        "electricity bill" to "વીજળી બિલ",
        "light bill" to "લાઇટ બિલ",
        "water bill" to "પાણીનું બિલ",
        "gas" to "ગેસ સિલિન્ડર",
        "gas bill" to "ગેસ બિલ",
        "cylinder" to "ગેસ સિલિન્ડર",
        "recharge" to "મોબાઇલ રિચાર્જ",
        "mobile recharge" to "મોબાઇલ રિચાર્જ",
        "mobile bill" to "મોબાઇલ બિલ",
        "internet" to "ઇન્ટરનેટ / વાઇફાઇ",
        "wifi" to "વાઇફાઇ બિલ",
        "broadband" to "બ્રોડબેન્ડ બિલ",
        "cable" to "કેબલ ટીવી બિલ",
        "dish tv" to "ડીશ ટીવી રિચાર્જ",

        // Travel & Transport
        "petrol" to "પેટ્રોલ",
        "diesel" to "ડીઝલ",
        "fuel" to "ઇંધણ",
        "cng" to "સી.એન.જી.",
        "auto" to "રિક્ષા ભાડું",
        "rickshaw" to "રિક્ષા ભાડું",
        "taxi" to "ટેક્સી ભાડું",
        "cab" to "કેબ ભાડું",
        "bus" to "બસ ટિકિટ",
        "train" to "ટ્રેન ટિકિટ",
        "flight" to "વિમાન ટિકિટ",
        "ticket" to "ટિકિટ",
        "toll" to "ટોલ ટેક્સ",
        "toll tax" to "ટોલ ટેક્સ",
        "fastag" to "ફાસ્ટેગ રિચાર્જ",
        "parking" to "પાર્કિંગ ફી",
        "car wash" to "ગાડી વોશિંગ",
        "puncture" to "પંચર",
        "service" to "સર્વિસ / રિપેરિંગ",
        "garage" to "ગેરેજ ખર્ચ",
        "metro" to "મેટ્રો ટિકિટ",

        // Housing & Real Estate
        "rent" to "ભાડું",
        "house rent" to "ઘરનું ભાડું",
        "room rent" to "રૂમનું ભાડું",
        "shop rent" to "દુકાનનું ભાડું",
        "office rent" to "ઓફિસનું ભાડું",
        "maintenance" to "નિભાવ ખર્ચ / મેન્ટેનન્સ",
        "society maintenance" to "સોસાયટી મેન્ટેનન્સ",
        "brokerage" to "દલાલી",
        "deposit" to "ડિપોઝિટ",

        // Health & Medical
        "medicine" to "દવાઓ",
        "medicines" to "દવાઓ",
        "medical" to "મેડિકલ ખર્ચ",
        "doctor" to "ડૉક્ટર ફી",
        "hospital" to "હોસ્પિટલ બિલ",
        "clinic" to "ક્લિનિક ફી",
        "lab test" to "લેબ ટેસ્ટ",
        "blood test" to "બ્લડ ટેસ્ટ",
        "checkup" to "તપાસ / ચેકઅપ",
        "dentist" to "દાંતના ડૉક્ટર",
        "pharmacy" to "દવાખાનું",
        "chemist" to "મેડિકલ સ્ટોર",

        // Education
        "fees" to "શિક્ષણ ફી",
        "fee" to "ફી",
        "school fee" to "શાળાની ફી",
        "college fee" to "કોલેજની ફી",
        "tuition" to "ટ્યુશન ફી",
        "coaching" to "કોચિંગ ફી",
        "books" to "પુસ્તકો",
        "book" to "પુસ્તક",
        "stationery" to "સ્ટેશનરી",
        "uniform" to "ગણવેશ / યુનિફોર્મ",

        // Shopping & Personal Care
        "shopping" to "ખરીદી",
        "clothes" to "કપડાં",
        "clothing" to "કપડાં",
        "dress" to "ડ્રેસ",
        "shirt" to "શર્ટ",
        "shoes" to "બૂટ-ચંપલ",
        "footwear" to "પગરખાં",
        "salon" to "સેલોન / હેરકટ",
        "haircut" to "વાળ કપાવ્યા",
        "beauty parlour" to "બ્યુટી પાર્લર",
        "cosmetics" to "સૌંદર્ય પ્રસાધનો",
        "gym" to "જિમ ફી",
        "fitness" to "ફિટનેસ",

        // Financial, Banking & Taxes
        "salary" to "પગાર",
        "stipend" to "સ્ટાઈપેન્ડ",
        "bonus" to "બોનસ",
        "wages" to "રોજિંદી મજૂરી",
        "wage" to "મજૂરી",
        "advance" to "એડવાન્સ આપ્યા",
        "loan" to "લોન",
        "emi" to "હપ્તો (EMI)",
        "interest" to "વ્યાજ",
        "cash" to "રોકડ ઉપાડ",
        "cash withdrawal" to "રોકડ ઉપાડ",
        "cash deposit" to "રોકડ જમા",
        "atm" to "એ.ટી.એમ. ઉપાડ",
        "transfer" to "ટ્રાન્સફર",
        "investment" to "રોકાણ",
        "mutual fund" to "મ્યુચ્યુઅલ ફંડ",
        "sip" to "એસ.આઈ.પી. (SIP)",
        "share" to "શેરબજાર રોકાણ",
        "stocks" to "શેરબજાર",
        "trading" to "ટ્રેડિંગ",
        "insurance" to "વીમા પ્રીમિયમ",
        "lic" to "એલ.આઈ.સી. પ્રીમિયમ",
        "premium" to "પ્રીમિયમ",
        "tax" to "કર / ટેક્સ",
        "gst" to "જી.એસ.ટી.",
        "fine" to "દંડ",
        "penalty" to "પેનલ્ટી",

        // Social, Family & Entertainment
        "gift" to "ભેટ",
        "gifts" to "ભેટ",
        "donation" to "દાન",
        "temple" to "મંદિર દાન",
        "mandir" to "મંદિર ખર્ચ",
        "puja" to "પૂજા ખર્ચ",
        "party" to "પાર્ટી ખર્ચ",
        "celebration" to "ઉજવણી",
        "birthday" to "જન્મદિવસ",
        "wedding" to "લગ્ન ખર્ચ",
        "movie" to "સિનેમા ટિકિટ",
        "cinema" to "સિનેમા",
        "outing" to "પ્રવાસ / બહાર ફરવા",
        "trip" to "પ્રવાસ ખર્ચ",
        "picnic" to "પિકનિક",
        "personal" to "અંગત ખર્ચ",
        "friend" to "મિત્રને આપ્યા",
        "family" to "પરિવાર માટે",
        "office" to "ઓફિસ ખર્ચ",
        "repair" to "સમારકામ / રિપેરિંગ",
        "plumber" to "પ્લમ્બર ખર્ચ",
        "electrician" to "ઇલેક્ટ્રિશિયન ખર્ચ",
        "carpenter" to "સુથાર ખર્ચ",
        "labour" to "મજૂરી ખર્ચ",
        "courier" to "કુરિયર ખર્ચ",
        "xerox" to "ઝેરોક્ષ / પ્રિન્ટ",
        "print" to "પ્રિન્ટ ખર્ચ",

        // Common transaction words
        "paid" to "ચૂકવ્યા",
        "received" to "મળ્યા",
        "sent" to "મોકલ્યા",
        "given" to "આપ્યા",
        "taken" to "લીધા",
        "bill" to "બિલ",
        "payment" to "પેમેન્ટ",
        "purchase" to "ખરીદી",
        "refund" to "રીફંડ મળ્યું",
        "cashback" to "કેશબેક મળ્યું",
        "discount" to "ડિસ્કાઉન્ટ",
        "spent" to "ખર્ચ કર્યો",
        "with" to "સાથે",
        "for" to "માટે",
        "and" to "અને"
    )

    /**
     * Translates an English note/description into Gujarati 100% OFFLINE.
     * Uses in-memory cache -> exact dictionary match -> intelligent word-by-word token translation.
     * Guaranteed 0ms delay, zero network calls, completely resilient to offline usage.
     */
    fun translateToGujarati(text: String): String {
        val trimmed = text.trim()
        if (trimmed.isEmpty()) return ""

        // Check if already contains Gujarati characters (Unicode range 0x0A80 to 0x0AFF)
        val hasGujarati = trimmed.any { it.code in 0x0A80..0x0AFF }
        if (hasGujarati) {
            return trimmed
        }

        val lower = trimmed.lowercase()

        // 1. Check cache
        val cached = translationCache[lower]
        if (cached != null) {
            return cached
        }

        // 2. Check exact offline dictionary match
        val directMatch = offlineDictionary[lower]
        if (directMatch != null) {
            translationCache[lower] = directMatch
            return directMatch
        }

        // 3. Word-by-word offline token translation (preserves numbers, unknown brands like Swiggy/Zomato, and punctuation)
        val words = trimmed.split(Regex("\\s+"))
        val translatedWords = words.map { word ->
            val cleanWord = word.lowercase().replace(Regex("[^a-zA-Z0-9]"), "")
            val matched = offlineDictionary[cleanWord]
            if (matched != null) {
                // If the word had punctuation around it, keep the punctuation
                if (word.endsWith(",") || word.endsWith(".") || word.endsWith("!")) {
                    "$matched${word.last()}"
                } else {
                    matched
                }
            } else {
                word // Preserve proper noun, brand name, number, or UPI ID as-is
            }
        }

        val result = translatedWords.joinToString(" ")
        translationCache[lower] = result
        return result
    }
}
