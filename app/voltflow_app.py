"""VoltFlow : application Streamlit in Snowflake.

Lit exclusivement la couche MARTS. Aucune requete ne touche RAW ni
STAGING, ce qui permet de faire tourner l application sous le role
VOLTFLOW_REPORTER, qui n a qu un droit de lecture sur les marts.
"""

import pandas as pd
import pydeck as pdk
import streamlit as st
from snowflake.snowpark.context import get_active_session

st.set_page_config(page_title="VoltFlow", layout="wide")
session = get_active_session()

COULEURS = {
    "ultra_rapide": [229, 57, 53],
    "rapide": [245, 145, 32],
    "accelere": [41, 181, 232],
    "normal": [120, 134, 150],
}

st.title("VoltFlow")
st.caption("Infrastructure de recharge pour vehicules electriques en France")


@st.cache_data(show_spinner="Chargement des stations...")
def charger_stations() -> pd.DataFrame:
    """Une ligne par station, filtree sur la France metropolitaine."""
    df = session.sql("""
        select
            station_nom,
            operateur,
            code_insee,
            longitude as lon,
            latitude  as lat,
            nb_points_de_charge,
            nb_ultra_rapide,
            puissance_max_kw
        from VOLTFLOW.MARTS.DIM_STATION
        where dans_france_metropolitaine = true
          and longitude is not null
          and latitude  is not null
    """).to_pandas()
    df.columns = [c.lower() for c in df.columns]
    return df


@st.cache_data(show_spinner=False)
def charger_communes() -> pd.DataFrame:
    """Vingt communes les mieux equipees."""
    df = session.sql("""
        select code_insee, nb_stations, nb_points_de_charge,
               pct_ultra_rapide, puissance_moyenne_kw
        from VOLTFLOW.MARTS.FCT_COMMUNE_RECHARGE
        order by nb_points_de_charge desc
        limit 20
    """).to_pandas()
    df.columns = [c.lower() for c in df.columns]
    return df


def formater(valeur: float) -> str:
    """Separateur de milliers par espace, usage francais."""
    return f"{int(valeur):,}".replace(",", " ")


def classer(puissance: float) -> str:
    """Reprend la logique de categorie_puissance definie dans dbt."""
    if pd.isna(puissance):
        return "normal"
    if puissance >= 150:
        return "ultra_rapide"
    if puissance >= 50:
        return "rapide"
    if puissance >= 22:
        return "accelere"
    return "normal"


stations = charger_stations()

# ------------------------------------------------------------- filtres
st.sidebar.header("Filtres")

operateurs = sorted(stations["operateur"].dropna().unique().tolist())
choix_operateurs = st.sidebar.multiselect("Operateur", operateurs)

puissance_min = st.sidebar.slider(
    "Puissance maximale de la station (kW)", 0, 400, 0, step=10
)

filtre = stations.copy()
if choix_operateurs:
    filtre = filtre[filtre["operateur"].isin(choix_operateurs)]
filtre = filtre[filtre["puissance_max_kw"].fillna(0) >= puissance_min]

# ----------------------------------------------------------------- kpi
c1, c2, c3, c4 = st.columns(4)
c1.metric("Stations", formater(len(filtre)))
c2.metric("Points de charge", formater(filtre["nb_points_de_charge"].sum()))
c3.metric("Points ultra rapides", formater(filtre["nb_ultra_rapide"].sum()))

mediane = filtre["puissance_max_kw"].median()
c4.metric("Puissance mediane", "n/a" if pd.isna(mediane) else f"{mediane:.0f} kW")

# --------------------------------------------------------------- carte
st.subheader("Repartition geographique")

if filtre.empty:
    st.warning("Aucune station ne correspond aux filtres.")
else:
    echantillon = filtre.sample(min(20000, len(filtre)), random_state=42).copy()
    echantillon["categorie"] = echantillon["puissance_max_kw"].apply(classer)
    echantillon["couleur"] = echantillon["categorie"].map(COULEURS)
    echantillon["puissance_txt"] = (
        echantillon["puissance_max_kw"].fillna(0).round(0).astype(int).astype(str) + " kW"
    )

    couche = pdk.Layer(
        "ScatterplotLayer",
        data=echantillon,
        get_position=["lon", "lat"],
        get_fill_color="couleur",
        get_radius=700,
        radius_min_pixels=1,
        radius_max_pixels=5,
        opacity=0.35,
        pickable=True,
    )

    st.pydeck_chart(
        pdk.Deck(
            layers=[couche],
            initial_view_state=pdk.ViewState(
                latitude=46.6, longitude=2.4, zoom=4.7, pitch=0
            ),
            map_style=None,
            tooltip={"text": "{station_nom}\n{operateur}\n{puissance_txt}"},
        ),
        use_container_width=True,
    )

    legende = " &nbsp;&nbsp;&nbsp; ".join(
        f"<span style='color:rgb({r},{g},{b});font-size:20px'>&#9679;</span> "
        f"{nom.replace('_', ' ')}"
        for nom, (r, g, b) in COULEURS.items()
    )
    st.markdown(legende, unsafe_allow_html=True)
    st.caption(f"Echantillon de {formater(len(echantillon))} stations affichees")

# ---------------------------------------------------------- operateurs
st.subheader("Principaux operateurs")

top_operateurs = (
    filtre.groupby("operateur")["nb_points_de_charge"]
    .sum()
    .sort_values(ascending=False)
    .head(10)
)
st.bar_chart(top_operateurs)

# ------------------------------------------------------------ communes
st.subheader("Communes les mieux equipees")
st.dataframe(charger_communes(), use_container_width=True, hide_index=True)
