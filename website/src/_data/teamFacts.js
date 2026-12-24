// What is true of one team and no other: when it began, where it plays, and the
// match its people look for first. One line each: slug | since | home | big match.
// Leave a field empty when it isn't certain; the page skips it.
const CLUBS = `
manchester-united|1878|Old Trafford|Liverpool, and Manchester City for the city
newcastle|1892|St James' Park|Sunderland, the Tyne-Wear derby
bournemouth|1899|Vitality Stadium|Southampton, along the coast
fulham|1879|Craven Cottage|Chelsea, just down the road
liverpool|1892|Anfield|Everton, the Merseyside derby
arsenal|1886|Emirates Stadium|Tottenham, the North London derby
everton|1878|Hill Dickinson Stadium|Liverpool, the Merseyside derby
tottenham|1882|Tottenham Hotspur Stadium|Arsenal, the North London derby
chelsea|1905|Stamford Bridge|Tottenham and Arsenal
manchester-city|1880|Etihad Stadium|Manchester United, the Manchester derby
brighton|1901|Amex Stadium|Crystal Palace, 45 miles up the road
crystal-palace|1905|Selhurst Park|Brighton, a rivalry with no map to explain it
brentford|1889|Gtech Community Stadium|Fulham, the West London derby
ipswich|1878|Portman Road|Norwich, the East Anglian derby
leeds|1919|Elland Road|Manchester United, the Roses rivalry
hull-city|1904|MKM Stadium|Leeds and Sheffield United, for Yorkshire
nottingham-forest|1865|City Ground|Derby County, the East Midlands derby
aston-villa|1874|Villa Park|Birmingham City, the Second City derby
sunderland|1879|Stadium of Light|Newcastle, the Tyne-Wear derby
coventry|1883|Coventry Building Society Arena|Leicester City, the M69 derby
barcelona|1899|Camp Nou|Real Madrid, El Clásico
atletico-madrid|1903|Metropolitano|Real Madrid, the Madrid derby
athletic-club|1898|San Mamés|Real Sociedad, the Basque derby
valencia|1919|Mestalla|Levante, the Valencia derby
villarreal|1923|Estadio de la Cerámica|Valencia, the regional derby
malaga||La Rosaleda|Sevilla and Granada, for Andalusia
sevilla|1890|Ramón Sánchez-Pizjuán|Real Betis, the Seville derby
celta-vigo|1923|Balaídos|Deportivo La Coruña, the Galician derby
levante|1909|Ciutat de València|Valencia, the Valencia derby
espanyol|1900|RCDE Stadium|Barcelona, the Barcelona derby
real-madrid|1902|Santiago Bernabéu|Barcelona, El Clásico
alaves|1921|Mendizorrotza|Athletic Club and Real Sociedad, for the Basque Country
real-betis|1907|La Cartuja, while the Benito Villamarín is rebuilt|Sevilla, the Seville derby
deportivo-la-coruna|1906|Riazor|Celta Vigo, the Galician derby
getafe|1983|Coliseum|Leganés, the derby of Madrid's south
real-sociedad|1909|Anoeta|Athletic Club, the Basque derby
osasuna|1920|El Sadar|Athletic Club and Real Sociedad, its nearest neighbours
rayo-vallecano|1924|Vallecas|Atlético and Real Madrid, across the city
elche|1923|Martínez Valero|Hércules, the Alicante derby
racing-santander|1913|El Sardinero|Real Oviedo and Sporting Gijón, along the north coast
lazio|1900|Stadio Olimpico|Roma, the Rome derby
sassuolo|1920|Mapei Stadium|Modena, the derby next door
ac-milan|1899|San Siro|Inter, the Milan derby
cagliari|1920|Unipol Domus|Every away match is across the sea
napoli|1926|Stadio Diego Armando Maradona|Juventus, north against south
udinese|1896|Stadio Friuli|Venezia, for the north-east
genoa|1893|Stadio Luigi Ferraris|Sampdoria, the Derby della Lanterna
juventus|1897|Allianz Stadium|Inter, the Derby d'Italia
as-roma|1927|Stadio Olimpico|Lazio, the Rome derby
atalanta|1907|The city stadium in Bergamo|Brescia, one valley over
bologna|1909|Stadio Renato Dall'Ara|Fiorentina, the derby over the Apennines
fiorentina|1926|Stadio Artemio Franchi|Juventus
torino|1906|Stadio Olimpico Grande Torino|Juventus, the Turin derby
inter|1908|San Siro|AC Milan, the Milan derby
frosinone|1928|Stadio Benito Stirpe|Latina, the Lazio region's own derby
venezia|1907|Stadio Pier Luigi Penzo|Hellas Verona and Udinese
parma|1913|Stadio Ennio Tardini|Reggiana, the Derby dell'Enza
lecce|1908|Stadio Via del Mare|Bari, the Derby di Puglia
como|1907|Stadio Giuseppe Sinigaglia|The Milan clubs, an hour down the line
monza|1912|Stadio Brianteo|Como, half an hour away
bayern-munchen|1900|Allianz Arena|Borussia Dortmund, Der Klassiker
sc-freiburg|1904|Europa-Park Stadion|VfB Stuttgart, Baden against Swabia
werder-bremen|1899|Weserstadion|Hamburger SV, the Nordderby
borussia-monchengladbach|1900|Borussia-Park|1. FC Köln, the Rhine derby
fsv-mainz-05|1905|MEWA Arena|Eintracht Frankfurt, across the Rhine
borussia-dortmund|1909|Westfalenstadion|Schalke 04, the Revierderby
1899-hoffenheim|1899|The arena in Sinsheim|VfB Stuttgart and Freiburg, for the south-west
bayer-leverkusen|1904|BayArena|1. FC Köln, ten miles away
eintracht-frankfurt|1899|Waldstadion|Mainz, across the Rhine
fc-augsburg|1907|WWK Arena|Bayern, the other end of the A8
vfb-stuttgart|1893|MHPArena|Freiburg, Swabia against Baden
rb-leipzig|2009|Red Bull Arena|Union Berlin, up the motorway
fc-schalke-04|1904|Veltins-Arena|Borussia Dortmund, the Revierderby
hamburger-sv|1887|Volksparkstadion|Werder Bremen, the Nordderby
union-berlin|1966|An der Alten Försterei|Hertha, the Berlin derby
sc-paderborn-07|1907|Home Deluxe Arena|Arminia Bielefeld, for East Westphalia
1-fc-koln|1948|RheinEnergieStadion|Borussia Mönchengladbach, the Rhine derby
sv-elversberg|1907|Waldstadion an der Kaiserlinde|1. FC Saarbrücken, for the Saarland
angers|1919|Stade Raymond-Kopa|Nantes, along the Loire
lille|1944|Stade Pierre-Mauroy|Lens, the Derby du Nord
lyon|1950|Groupama Stadium|Saint-Étienne, the Derby Rhône-Alpes
marseille|1899|Stade Vélodrome|Paris Saint-Germain, Le Classique
nice|1904|Allianz Riviera|Monaco, the Côte d'Azur derby
paris-saint-germain|1970|Parc des Princes|Marseille, Le Classique
monaco|1924|Stade Louis II|Nice, the Côte d'Azur derby
rennes|1901|Roazhon Park|Nantes, and Brest and Lorient for Brittany
strasbourg|1906|Stade de la Meinau|Metz, the derby of the east
toulouse|1970|Stadium de Toulouse|Bordeaux, the Derby de la Garonne
lorient|1926|Stade du Moustoir|Rennes and Brest, for Brittany
stade-brestois-29|1950|Stade Francis-Le Blé|Rennes and Lorient, for Brittany
auxerre|1905|Stade de l'Abbé-Deschamps|Troyes, an hour to the north-east
estac-troyes|1986|Stade de l'Aube|Reims, the derby of Champagne
le-havre|1884|Stade Océane|Caen, the Normandy derby
paris-fc|1969|Stade Jean-Bouin|Paris Saint-Germain, whose ground is across the street
lens|1906|Stade Bollaert-Delelis|Lille, the Derby du Nord
le-mans|1985|Stade Marie-Marvingt|Angers and Laval, for the Maine
atlanta-hawks|1946|State Farm Arena|
boston-celtics|1946|TD Garden|The Lakers, the NBA's oldest argument
brooklyn-nets|1967|Barclays Center|The Knicks, two boroughs over
charlotte-hornets|1988|Spectrum Center|
chicago-bulls|1966|United Center|The Pistons, since the late eighties
cleveland-cavaliers|1970|Rocket Arena|The Warriors, after four Finals in a row
dallas-mavericks|1980|American Airlines Center|The Spurs and Rockets, for Texas
denver-nuggets|1967|Ball Arena|
detroit-pistons|1937, as the Fort Wayne Zollner Pistons|Little Caesars Arena|The Bulls, since the late eighties
golden-state-warriors|1946, in Philadelphia|Chase Center|The Lakers, for California
houston-rockets|1967, in San Diego|Toyota Center|The Mavericks and Spurs, for Texas
indiana-pacers|1967|Gainbridge Fieldhouse|The Knicks, on and off since the nineties
la-clippers|1970, as the Buffalo Braves|Intuit Dome|The Lakers, who shared their arena until 2024
los-angeles-lakers|1947, in Minneapolis|Crypto.com Arena|The Celtics, the NBA's oldest argument
memphis-grizzlies|1995, in Vancouver|FedExForum|
miami-heat|1988|Kaseya Center|The Celtics and Knicks, mostly in May
milwaukee-bucks|1968|Fiserv Forum|The Bulls, ninety miles south
minnesota-timberwolves|1989|Target Center|
new-orleans-pelicans|2002|Smoothie King Center|
new-york-knicks|1946|Madison Square Garden|The Nets, two boroughs over
oklahoma-city-thunder|1967, as the Seattle SuperSonics|Paycom Center|The Nuggets and Mavericks
orlando-magic|1989|Kia Center|The Heat, for Florida
philadelphia-76ers|1946, as the Syracuse Nationals|Xfinity Mobile Arena|The Celtics
phoenix-suns|1968|Mortgage Matchup Center|
portland-trail-blazers|1970|Moda Center|
sacramento-kings|1945, as the Rochester Royals|Golden 1 Center|The Warriors, up and down Interstate 80
san-antonio-spurs|1967, as the Dallas Chaparrals|Frost Bank Center|The Mavericks and Rockets, for Texas
toronto-raptors|1995|Scotiabank Arena|
utah-jazz|1974, in New Orleans|Delta Center|
washington-wizards|1961, as the Chicago Packers|Capital One Arena|
arizona-cardinals|1898, in Chicago|State Farm Stadium|
atlanta-falcons|1966|Mercedes-Benz Stadium|The Saints
baltimore-ravens|1996|M&T Bank Stadium|The Steelers
buffalo-bills|1960|Highmark Stadium|The Dolphins and Jets, twice a year each
carolina-panthers|1995|Bank of America Stadium|The Falcons and Saints
chicago-bears|1919, as the Decatur Staleys|Soldier Field|The Packers, the NFL's oldest rivalry
cincinnati-bengals|1968|Paycor Stadium|The Browns, the Battle of Ohio
cleveland-browns|1946|Huntington Bank Field|The Steelers, and the Bengals for Ohio
dallas-cowboys|1960|AT&T Stadium|The Eagles, Commanders and Giants
denver-broncos|1960|Empower Field at Mile High|The Raiders and Chiefs
detroit-lions|1930, as the Portsmouth Spartans|Ford Field|The Packers and Bears
green-bay-packers|1919|Lambeau Field|The Bears, the NFL's oldest rivalry
houston-texans|2002|Reliant Stadium|The Colts and Titans
indianapolis-colts|1953, in Baltimore|Lucas Oil Stadium|The Texans and Titans
jacksonville-jaguars|1995|EverBank Stadium|The Titans
kansas-city-chiefs|1960, as the Dallas Texans|Arrowhead Stadium|The Raiders and Broncos
las-vegas-raiders|1960, in Oakland|Allegiant Stadium|The Chiefs and Broncos
los-angeles-chargers|1960|SoFi Stadium|The Raiders and Chiefs
los-angeles-rams|1936, in Cleveland|SoFi Stadium|The 49ers, for California
miami-dolphins|1966|Hard Rock Stadium|The Jets and Bills
minnesota-vikings|1961|U.S. Bank Stadium|The Packers
new-england-patriots|1960|Gillette Stadium|The Jets
new-orleans-saints|1967|Caesars Superdome|The Falcons
new-york-giants|1925|MetLife Stadium|The Eagles and Cowboys
new-york-jets|1960, as the Titans of New York|MetLife Stadium|The Patriots, and the Giants for the city
philadelphia-eagles|1933|Lincoln Financial Field|The Cowboys and Giants
pittsburgh-steelers|1933|Acrisure Stadium|The Ravens
san-francisco-49ers|1946|Levi's Stadium|The Seahawks and Rams
seattle-seahawks|1976|Lumen Field|The 49ers
tampa-bay-buccaneers|1976|Raymond James Stadium|The Saints and Falcons
tennessee-titans|1960, as the Houston Oilers|Nissan Stadium|The Colts and Texans
washington-commanders|1932, in Boston|Northwest Stadium|The Cowboys
arizona-diamondbacks|1998|Chase Field|The Dodgers
athletics|1901, in Philadelphia|Sutter Health Park, on the way to Las Vegas|
atlanta-braves|1871, in Boston|Truist Park|The Mets and Phillies
baltimore-orioles|1901, in Baltimore since 1954|Camden Yards|The Nationals, down the parkway
boston-red-sox|1901|Fenway Park|The Yankees
chicago-cubs|1876|Wrigley Field|The Cardinals, and the White Sox for the city
chicago-white-sox|1901|Rate Field|The Cubs, the Crosstown Classic
cincinnati-reds|1882|Great American Ball Park|The Cardinals, and the Guardians for Ohio
cleveland-guardians|1901|Progressive Field|The Tigers, and the Reds for Ohio
colorado-rockies|1993|Coors Field|
detroit-tigers|1901|Comerica Park|The Guardians and White Sox
houston-astros|1962|Daikin Park|The Rangers, the Lone Star Series
kansas-city-royals|1969|Kauffman Stadium|The Cardinals, across Missouri
los-angeles-angels|1961|Angel Stadium|The Dodgers, the Freeway Series
los-angeles-dodgers|1883, in Brooklyn|Dodger Stadium|The Giants, since both were in New York
miami-marlins|1993|loanDepot park|The Rays, for Florida
milwaukee-brewers|1969, as the Seattle Pilots|American Family Field|The Cubs, ninety miles south
minnesota-twins|1901, in Washington|Target Field|
new-york-mets|1962|Citi Field|The Phillies, and the Yankees in the Subway Series
new-york-yankees|1903|Yankee Stadium|The Red Sox, and the Mets in the Subway Series
philadelphia-phillies|1883|Citizens Bank Park|The Mets
pittsburgh-pirates|1882|PNC Park|
san-diego-padres|1969|Petco Park|The Dodgers
san-francisco-giants|1883, in New York|Oracle Park|The Dodgers, since both were in New York
seattle-mariners|1977|T-Mobile Park|
st-louis-cardinals|1882|Busch Stadium|The Cubs
tampa-bay-rays|1998|Tropicana Field|The Marlins, for Florida
texas-rangers|1961, in Washington|Globe Life Field|The Astros, the Lone Star Series
toronto-blue-jays|1977|Rogers Centre|The Yankees and Red Sox
washington-nationals|1969, as the Montreal Expos|Nationals Park|The Orioles, up the parkway
anaheim-ducks|1993|Honda Center|The Kings, the Freeway Face-Off
boston-bruins|1924|TD Garden|The Canadiens
buffalo-sabres|1970|KeyBank Center|The Maple Leafs, across the border
calgary-flames|1972, in Atlanta||The Oilers, the Battle of Alberta
carolina-hurricanes|1972, as the New England Whalers|Lenovo Center|The Capitals
chicago-blackhawks|1926|United Center|The Blues and Red Wings
colorado-avalanche|1972, as the Quebec Nordiques|Ball Arena|The Red Wings, since the nineties
columbus-blue-jackets|2000|Nationwide Arena|The Penguins
dallas-stars|1967, in Minnesota|American Airlines Center|The Avalanche and Wild
detroit-red-wings|1926|Little Caesars Arena|The Blackhawks and Avalanche
edmonton-oilers|1972|Rogers Place|The Flames, the Battle of Alberta
florida-panthers|1993|Amerant Bank Arena|The Lightning, for Florida
los-angeles-kings|1967|Crypto.com Arena|The Ducks, the Freeway Face-Off
minnesota-wild|2000|Grand Casino Arena|The Stars, who left Minnesota in 1993
montreal-canadiens|1909|Bell Centre|The Bruins and Maple Leafs
nashville-predators|1998|Bridgestone Arena|
new-jersey-devils|1974, in Kansas City|Prudential Center|The Rangers, across the Hudson
new-york-islanders|1972|UBS Arena|The Rangers
new-york-rangers|1926|Madison Square Garden|The Islanders and Devils
ottawa-senators|1992|Canadian Tire Centre|The Maple Leafs, the Battle of Ontario
philadelphia-flyers|1967|Xfinity Mobile Arena|The Penguins, across Pennsylvania
pittsburgh-penguins|1967|PPG Paints Arena|The Flyers and Capitals
san-jose-sharks|1991|SAP Center|The Kings and Ducks, for California
seattle-kraken|2021|Climate Pledge Arena|The Canucks, up the coast
st-louis-blues|1967|Enterprise Center|The Blackhawks
tampa-bay-lightning|1992|Benchmark International Arena|The Panthers, for Florida
toronto-maple-leafs|1917|Scotiabank Arena|The Canadiens, and the Senators for Ontario
utah-mammoth|2024|Delta Center|
vancouver-canucks|1970|Rogers Arena|The Flames and Oilers, and the Kraken down the coast
vegas-golden-knights|2017|T-Mobile Arena|
washington-capitals|1974|Capital One Arena|The Penguins
winnipeg-jets|1999, as the Atlanta Thrashers|Canada Life Centre|The Wild, the nearest thing to a neighbour
chennai-super-kings|2008|M. A. Chidambaram Stadium|Mumbai Indians
mumbai-indians|2008|Wankhede Stadium|Chennai Super Kings
royal-challengers-bengaluru|2008|M. Chinnaswamy Stadium|Chennai Super Kings, the southern derby
kolkata-knight-riders|2008|Eden Gardens|Mumbai Indians
sunrisers-hyderabad|2013|Rajiv Gandhi International Stadium|
delhi-capitals|2008, as the Delhi Daredevils|Arun Jaitley Stadium|Punjab Kings, for the north
rajasthan-royals|2008|Sawai Mansingh Stadium|
punjab-kings|2008, as Kings XI Punjab|The new stadium in Mullanpur|Delhi Capitals, for the north
gujarat-titans|2022|Narendra Modi Stadium|
lucknow-super-giants|2022|Ekana Stadium|hertha-berlin|1892|Olympiastadion|Union Berlin, across the city
hertha-berlin|1892|Olympiastadion|Union Berlin, across the city
st-pauli|1910|Millerntor-Stadion|Hamburger SV, the Hamburg derby
wolfsburg|1945|Volkswagen Arena|Hannover 96 and Eintracht Braunschweig, for Lower Saxony
hannover-96|1896|The old Niedersachsenstadion|Eintracht Braunschweig, the Lower Saxony derby
nurnberg|1900|Max-Morlock-Stadion|Greuther Fürth, the Franconian derby
girona|1930|Montilivi|Espanyol and Barcelona, for Catalonia
mallorca|1916|Son Moix|Every away match is across the sea
sampdoria|1946|Stadio Luigi Ferraris|Genoa, the Derby della Lanterna
palermo|1900|Stadio Renzo Barbera|Catania, the Sicilian derby
saint-etienne|1919|Stade Geoffroy-Guichard|Lyon, 60 km away
nantes|1943|Stade de la Beaujoire|Rennes, the derby of the west
leicester-city|1884|King Power Stadium|Nottingham Forest and Derby County, for the East Midlands
sheffield-wednesday|1867|Hillsborough|Sheffield United, the Steel City derby
huddersfield-town|1908||Leeds United and Bradford City
atletico-nacional|1947|Atanasio Girardot|Independiente Medellín, the Clásico Paisa
millonarios|1946|El Campín|Independiente Santa Fe, the Bogotá derby
colo-colo|1925|Estadio Monumental|Universidad de Chile, the Superclásico
penarol|1891|Campeón del Siglo|Nacional, the Uruguayan clásico
nacional|1899|Gran Parque Central|Peñarol, the Uruguayan clásico
kaizer-chiefs|1970|FNB Stadium|Orlando Pirates, the Soweto derby
orlando-pirates|1937|Orlando Stadium|Kaizer Chiefs, the Soweto derby
mamelodi-sundowns|1970|Loftus Versfeld|Orlando Pirates and Kaizer Chiefs, for the title
persib-bandung|1933|Gelora Bandung Lautan Api|Persija, Indonesia's biggest rivalry
persija-jakarta|1928|Jakarta International Stadium|Persib, Indonesia's biggest rivalry
persebaya-surabaya|1927|Gelora Bung Tomo|Arema, the East Java derby
zenit|1925|Gazprom Arena|Spartak Moscow
spartak-moscow|1922|Lukoil Arena|CSKA Moscow, the biggest of the Moscow derbies
cska-moscow|1911|VEB Arena|Spartak Moscow, the biggest of the Moscow derbies
rb-salzburg|1933|The stadium at Wals-Siezenheim, by the motorway|Rapid Vienna and Sturm Graz
rapid-vienna|1899|Allianz Stadion|Austria Vienna, the Vienna derby
bodo-glimt|1916|Aspmyra|Tromsø, the derby of the north
rosenborg|1917|Lerkendal|Brann and Molde
malmo-ff|1910|Eleda Stadion|Helsingborg, and IFK Göteborg for the title
aik|1891|The national stadium in Solna|Djurgården and Hammarby, the Stockholm derbies
alianza-lima|1901|Estadio Alejandro Villanueva|Universitario, the Peruvian clásico
universitario|1924|Estadio Monumental|Alianza Lima, the Peruvian clásico
barcelona-sc|1925|Estadio Monumental in Guayaquil|Emelec, the Clásico del Astillero
fortaleza|1918|Arena Castelão|Ceará, the Clássico-Rei
ceara|1914|Arena Castelão|Fortaleza, the Clássico-Rei
sport-recife|1905|Ilha do Retiro|Náutico and Santa Cruz, the Recife derbies
mohammedan-sc|1891||Mohun Bagan and East Bengal, for Kolkata
gokulam-kerala|2017|EMS Stadium in Kozhikode|
barcelona-women|1988|Estadi Johan Cruyff|Real Madrid, El Clásico
real-madrid-women|2020|Estadio Alfredo Di Stéfano|Barcelona, El Clásico
ol-lyonnes|2004|Groupama Stadium|Paris Saint-Germain
psg-women|1971||OL Lyonnes, for the title
mumbai-cricket||Wankhede Stadium|Karnataka and Delhi
delhi-cricket||Arun Jaitley Stadium|Mumbai and Punjab
karnataka-cricket||M. Chinnaswamy Stadium|Mumbai and Tamil Nadu
bengal-cricket||Eden Gardens|Mumbai and Karnataka
baroda-cricket|||Gujarat and Saurashtra, its neighbours
vidarbha-cricket||The VCA Stadium at Jamtha|Mumbai
kerala-cricket|||Tamil Nadu and Karnataka, its neighbours
sydney-sixers-women|2015|North Sydney Oval|Sydney Thunder, the Sydney derby
perth-scorchers-women|2015|The WACA Ground|Adelaide Strikers, beaten in the 2021 final
adelaide-strikers-women|2015|Karen Rolton Oval|Brisbane Heat, beaten by three runs in the 2023 final
surrey-cricket|1845|The Oval|Middlesex, the London derby
yorkshire-cricket|1863|Headingley|Lancashire, the Roses match
lancashire-cricket|1864|Old Trafford|Yorkshire, the Roses match
somerset-cricket|1875|The County Ground in Taunton|Gloucestershire, the West Country derby
new-south-wales-cricket|1856|Sydney Cricket Ground|Victoria
victoria-cricket|1851|Melbourne Cricket Ground and the Junction Oval|New South Wales
queensland-cricket|1893|The Gabba|New South Wales
south-carolina-womens-basketball||Colonial Life Arena|LSU and Tennessee
uconn-womens-basketball||Gampel Pavilion|Tennessee and Notre Dame
lsu-womens-basketball||Pete Maravich Assembly Center|South Carolina
`;

// Football nations: first World Cup | what they play between World Cups | big match.
const EURO = "the European Championship and Nations League", AFCON = "the Africa Cup of Nations", ASIA = "the Asian Cup", COPA = "the Copa América", GOLD = "the Gold Cup and Nations League";
const NATIONS = {
  belgium: [1930, EURO, "Netherlands, the Low Countries derby"], france: [1930, EURO, "Italy and Germany"], croatia: [1998, EURO, "Serbia"], sweden: [1934, EURO, "Denmark, over the bridge"],
  brazil: [1930, COPA, "Argentina, the Superclásico de las Américas"], uruguay: [1930, COPA, "Argentina, across the River Plate"], colombia: [1962, COPA, "Venezuela and Ecuador"], spain: [1934, EURO, "Portugal, the Iberian derby"],
  england: [1950, EURO, "Scotland, the oldest international there is"], panama: [2018, GOLD, "Costa Rica"], japan: [1998, ASIA, "South Korea"], senegal: [2002, AFCON, "Gambia, which it surrounds"],
  switzerland: [1934, EURO, "Austria and Germany"], mexico: [1930, GOLD, "the USA"], "south-korea": [1954, ASIA, "Japan"], australia: [1974, ASIA, "New Zealand, and Japan in qualifying"],
  iran: [1978, ASIA, "Iraq and Saudi Arabia"], "saudi-arabia": [1994, ASIA, "Iran and Qatar"], germany: [1934, EURO, "Netherlands and England"], argentina: [1930, COPA, "Brazil, the Superclásico de las Américas"],
  portugal: [1966, EURO, "Spain, the Iberian derby"], tunisia: [1978, AFCON, "Algeria and Morocco, for the Maghreb"], morocco: [1970, AFCON, "Algeria, for the Maghreb"], egypt: [1934, AFCON, "Algeria"],
  czechia: ["1934, as Czechoslovakia", EURO, "Slovakia"], austria: [1934, EURO, "Germany and Hungary"], turkiye: [1954, EURO, "Greece"], norway: [1938, EURO, "Sweden and Denmark"],
  scotland: [1954, EURO, "England, the oldest international there is"], "bosnia-and-herzegovina": [2014, EURO, "Croatia and Serbia"], netherlands: [1934, EURO, "Germany and Belgium"], "ivory-coast": [2006, AFCON, "Ghana, next door"],
  ghana: [2006, AFCON, "Nigeria, the Jollof derby"], "congo-dr": ["1974, as Zaire", AFCON, "Congo, across the river"], "south-africa": [1998, AFCON, "Nigeria and Zimbabwe"], algeria: [1982, AFCON, "Morocco and Egypt"],
  "cape-verde-islands": [2026, AFCON, "Senegal, the nearest coast"], jordan: [2026, ASIA, "Iraq and Syria"], iraq: [1986, ASIA, "Iran and Kuwait"], uzbekistan: [2026, ASIA, "Iran"], qatar: [2022, ASIA, "Saudi Arabia and the UAE"],
  paraguay: [1930, COPA, "Bolivia and Argentina"], ecuador: [2002, COPA, "Peru"], usa: [1930, GOLD, "Mexico"], haiti: [1974, GOLD, "Jamaica, for the Caribbean"], "new-zealand": [1982, "the OFC Nations Cup", "Australia"],
  canada: [1986, GOLD, "the USA"], curacao: [2026, GOLD, "Suriname and Aruba"],
  "india": [null, "the AFC Asian Cup", "Pakistan and Bangladesh"],
  "usa-women": [1991, "the Olympics and the CONCACAF W Championship", "Canada and Brazil"],
  "england-women": [1995, "the European Championship", "Germany, and Spain in finals"],
  "spain-women": [2015, "the European Championship and the Olympics", "England, in finals"],
  "brazil-women": [1991, "the Copa América and the Olympics", "The USA"],
};

// Cricket nations: first Test | big match.
const TESTS = {
  "india-cricket": [1932, "Pakistan, and Australia for the Border-Gavaskar Trophy"], "australia-cricket": [1877, "England, for the Ashes"], "england-cricket": [1877, "Australia, for the Ashes"],
  "pakistan-cricket": [1952, "India"], "south-africa-cricket": [1889, "Australia and England"], "new-zealand-cricket": [1930, "Australia, for the Trans-Tasman Trophy"], "sri-lanka-cricket": [1982, "India and Bangladesh"],
  "west-indies-cricket": [1928, "England, for the Richards-Botham Trophy"], "bangladesh-cricket": [2000, "Sri Lanka and India"], "afghanistan-cricket": [2018, "Pakistan"], "ireland-cricket": [2018, "England, next door"], "zimbabwe-cricket": [1992, "South Africa, next door"],
};

const facts = {};
for (const row of CLUBS.trim().split("\n")) {
  const [slug, since, home, big] = row.split("|");
  facts[slug] = [["Playing since", since], ["Home", home], ["Big match", big]];
}
for (const [slug, [first, also, big]] of Object.entries(NATIONS)) facts[slug] = [["First World Cup", first && String(first)], ["Also plays in", also], ["Big match", big]];
for (const [slug, [first, big]] of Object.entries(TESTS)) facts[slug] = [["First Test", String(first)], ["Plays", "Tests, one-day internationals and T20s"], ["Big match", big]];
const upper = (s) => s.charAt(0).toUpperCase() + s.slice(1);
for (const slug in facts) facts[slug] = facts[slug].filter((f) => f[1]).map(([k, v]) => [k, upper(v)]);

export default facts;
