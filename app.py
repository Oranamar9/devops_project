from flask import Flask, render_template, request
import requests
import time
from prometheus_client import Counter, Histogram, generate_latest, CONTENT_TYPE_LATEST

app = Flask(__name__)

def get_coor(city_name):
    """
    Fetches geographical coordinates and location details for a given city.

    Uses the Open-Meteo Geocoding API to retrieve latitude, longitude,
    city name, and country.

    Args:
        city_name (str): The name of the city to search for.

    Returns:
        tuple: A tuple containing (latitude, longitude, country, city).
               Returns (None, None, None, None) if the request fails or
               no results are found.
    """

    geo_url = f"https://geocoding-api.open-meteo.com/v1/search?name={city_name}&count=1&language=en&format=json"
    try:
        response = requests.get(geo_url).json()
    except Exception:
        return None,None,None,None

    if "results" in response:
        first_response= response["results"][0]

        latitude= first_response['latitude']
        longitude = first_response['longitude']
        city=first_response['name']

        if "country" in first_response:
            country = ", " + first_response['country']
        else:
            country= ""

        return [latitude,longitude,country,city]

    return None,None,None,None

def filter_data(weather_data):
    """
    Extracts and organizes specific weather metrics from the API response.

    Args:
        weather_data (dict): The JSON response dictionary from the Open-Meteo API.

    Returns:
        list: A list of lists containing [dates, night_temps, day_temps, humidity].
    """


    daily=weather_data["daily"]
    dates=[]
    night_temp=[]
    day_temp=[]
    hum=[]

    for i in range(0,7):
        dates.append(daily["time"][i])
        night_temp.append(daily["apparent_temperature_min"][i])
        day_temp.append(daily["apparent_temperature_max"][i])
        hum.append(daily["relative_humidity_2m_mean"][i])

    return[dates,night_temp,day_temp,hum]

REQUEST_CITY= Counter('app_weather_search_total', 'Total city searches per city', ['city'])

@app.route('/', methods=['GET', 'POST'])
def weather_ch():
    """
    Handles the main weather application route.

    GET: Renders the home page.
    POST: Processes the city name from the form, fetches coordinates and
        weather data, and returns the results to the template.

    Returns:
        str: The rendered HTML content of 'index.html'.
    """

    weather_data= None
    city_ds= None
    country_ds=None
    filtered=None

    if request.method == "POST":
        city = request.form.get("city")
        lat,lon,country_tmp,city_tmp=get_coor(city)

        if lat is not None and lon is not None:
            city_ds=city_tmp
            country_ds=country_tmp
            weather_url=f"https://api.open-meteo.com/v1/forecast?latitude={lat}&longitude={lon}&daily=apparent_temperature_min,apparent_temperature_max,relative_humidity_2m_mean"
            weather_data = requests.get(weather_url).json()
            filtered=filter_data(weather_data)
            REQUEST_CITY.labels(city=city_ds).inc()


    return render_template("index.html",weather=filtered, city=city_ds, country=country_ds)

REQUEST_COUNT = Counter('app_http_requests_total', 'Total HTTP Requests', ['method', 'endpoint', 'status'])
REQUEST_LATENCY = Histogram('app_http_request_duration_seconds', 'HTTP Request Latency', ['endpoint'])


@app.before_request
def start_timer():
    request.start_time = time.time()

@app.after_request
def log_request(response):
    latency = time.time() - request.start_time
    REQUEST_COUNT.labels(method=request.method, endpoint=request.path, status=str(response.status_code)).inc()
    REQUEST_LATENCY.labels(endpoint=request.path).observe(latency)
    return response

@app.route('/metrics')
def metrics():
    return generate_latest(), 200, {'Content-Type': CONTENT_TYPE_LATEST}
    
if __name__ == "__main__":
    app.run(host='0.0.0.0', port=5000, debug=False)
