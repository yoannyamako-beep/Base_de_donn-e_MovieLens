CREATE DATABASE projet2;
GO
USE projet2;
GO


  -- TABLES PRINCIPALES
  

-- TABLE FILM
CREATE TABLE Film (
    movie_id INT PRIMARY KEY,
    title VARCHAR(255) NOT NULL,
    release_year INT
);

-- TABLE GENRE
CREATE TABLE Genre (
    genre_id INT IDENTITY(1,1) PRIMARY KEY,
    name VARCHAR(100) NOT NULL UNIQUE
);

-- TABLE FILM_GENRE (N-N)
CREATE TABLE Film_Genre (
    movie_id INT NOT NULL,
    genre_id INT NOT NULL,
    PRIMARY KEY (movie_id, genre_id),
    FOREIGN KEY (movie_id) REFERENCES Film(movie_id) ON DELETE CASCADE,
    FOREIGN KEY (genre_id) REFERENCES Genre(genre_id) ON DELETE CASCADE
);

-- TABLE UTILISATEUR
CREATE TABLE Utilisateur (
    user_id INT PRIMARY KEY
);

-- TABLE TAG
CREATE TABLE Tag (
    tag_id INT IDENTITY(1,1) PRIMARY KEY,
    tag_text VARCHAR(100) NOT NULL UNIQUE
);

-- TABLE FILM_TAG
CREATE TABLE Film_Tag (
    film_tag_id INT IDENTITY(1,1) PRIMARY KEY,
    movie_id INT NOT NULL,
    user_id INT NOT NULL,
    tag_id INT NOT NULL,
    tag_timestamp DATETIME NOT NULL,

    FOREIGN KEY (movie_id) REFERENCES Film(movie_id) ON DELETE CASCADE,
    FOREIGN KEY (user_id) REFERENCES Utilisateur(user_id) ON DELETE CASCADE,
    FOREIGN KEY (tag_id) REFERENCES Tag(tag_id) ON DELETE CASCADE
);


 --  INDEXES (PERFORMANCE ANALYTIQUE)


CREATE INDEX idx_film_tag_movie ON Film_Tag(movie_id);
CREATE INDEX idx_film_tag_user  ON Film_Tag(user_id);
CREATE INDEX idx_film_tag_tag   ON Film_Tag(tag_id);
CREATE INDEX idx_film_genre_genre ON Film_Genre(genre_id);

-- TABLES TEMPORAIRES D’IMPORT


CREATE TABLE movies_tmp (
    movieId INT,
    title VARCHAR(255),
    genres VARCHAR(255)
);

CREATE TABLE tags_tmp (
    userId INT,
    movieId INT,
    tag VARCHAR(100),
    timestamp BIGINT
);


--   IMPORT CSV
   

BULK INSERT movies_tmp
FROM 'C:\Users\hienp\Downloads\ml-latest-small\ml-latest-small\movies.csv'
WITH (
    FORMAT = 'CSV',
    FIRSTROW = 2,
    FIELDTERMINATOR = ',',
    ROWTERMINATOR = '\n',
    CODEPAGE = '65001'
);

BULK INSERT tags_tmp
FROM 'C:\Users\hienp\Downloads\ml-latest-small\ml-latest-small\tags.csv'
WITH (
    FORMAT = 'CSV',
    FIRSTROW = 2,
    FIELDTERMINATOR = ',',
    ROWTERMINATOR = '\n',
    CODEPAGE = '65001'
);


--   INSERTIONS NORMALISÉES
 

-- FILMS
INSERT INTO Film(movie_id, title, release_year)
SELECT
    movieId,
    title,
    TRY_CAST(SUBSTRING(title, LEN(title) - 4, 4) AS INT)
FROM movies_tmp;

-- UTILISATEURS
INSERT INTO Utilisateur(user_id)
SELECT DISTINCT userId
FROM tags_tmp;

-- TAGS
INSERT INTO Tag(tag_text)
SELECT DISTINCT LOWER(LTRIM(RTRIM(tag)))
FROM tags_tmp
WHERE tag IS NOT NULL;

-- FILM_TAG
INSERT INTO Film_Tag(movie_id, user_id, tag_id, tag_timestamp)
SELECT
    tt.movieId,
    tt.userId,
    t.tag_id,
    DATEADD(SECOND, tt.timestamp, '1970-01-01')
FROM tags_tmp tt
JOIN Tag t
  ON t.tag_text = LOWER(LTRIM(RTRIM(tt.tag)));

-- GENRES
INSERT INTO Genre(name)
SELECT DISTINCT
    LTRIM(RTRIM(value))
FROM movies_tmp
CROSS APPLY STRING_SPLIT(genres, '|')
WHERE genres IS NOT NULL;

-- FILM_GENRE
INSERT INTO Film_Genre(movie_id, genre_id)
SELECT DISTINCT
    m.movieId,
    g.genre_id
FROM movies_tmp m
CROSS APPLY STRING_SPLIT(m.genres, '|') s
JOIN Genre g
  ON g.name = LTRIM(RTRIM(s.value));


--   FONCTIONS & VUES ANALYTIQUES
   

GO
CREATE FUNCTION FilmsParGenre (@genre VARCHAR(100))
RETURNS TABLE
AS
RETURN (
    SELECT
        f.movie_id,
        f.title,
        f.release_year,
        COUNT(ft.film_tag_id) AS nb_tags,
        COUNT(DISTINCT ft.user_id) AS nb_utilisateurs
    FROM Film f
    JOIN Film_Genre fg ON f.movie_id = fg.movie_id
    JOIN Genre g ON fg.genre_id = g.genre_id
    LEFT JOIN Film_Tag ft ON f.movie_id = ft.movie_id
    WHERE g.name = @genre
    GROUP BY f.movie_id, f.title, f.release_year
);
GO

CREATE FUNCTION UtilisateursActifs (@annee INT)
RETURNS TABLE
AS
RETURN (
    SELECT TOP 10
        u.user_id,
        COUNT(*) AS nb_tags,
        COUNT(DISTINCT ft.movie_id) AS nb_films,
        MIN(ft.tag_timestamp) AS premier_tag,
        MAX(ft.tag_timestamp) AS dernier_tag
    FROM Utilisateur u
    JOIN Film_Tag ft ON u.user_id = ft.user_id
    WHERE YEAR(ft.tag_timestamp) = @annee
    GROUP BY u.user_id
    ORDER BY nb_tags DESC
);
GO

CREATE VIEW PopulariteFilms AS
SELECT
    f.movie_id,
    f.title,
    g.genres,
    COUNT(ft.film_tag_id) AS nb_tags,
    COUNT(DISTINCT ft.user_id) AS nb_utilisateurs,
    MIN(ft.tag_timestamp) AS premier_tag,
    MAX(ft.tag_timestamp) AS dernier_tag,
    DATEDIFF(DAY, MIN(ft.tag_timestamp), MAX(ft.tag_timestamp)) AS anciennete_jours
FROM Film f
JOIN Film_Tag ft ON f.movie_id = ft.movie_id
LEFT JOIN (
    SELECT
        fg.movie_id,
        STRING_AGG(g.name, '|') AS genres
    FROM Film_Genre fg
    JOIN Genre g ON fg.genre_id = g.genre_id
    GROUP BY fg.movie_id
) g ON f.movie_id = g.movie_id
GROUP BY f.movie_id, f.title, g.genres;
GO

CREATE FUNCTION TagsCommuns (@f1 INT, @f2 INT)
RETURNS TABLE
AS
RETURN (
    SELECT
        t.tag_text,
        COUNT(DISTINCT CASE WHEN ft.movie_id = @f1 THEN ft.user_id END) AS users_film1,
        COUNT(DISTINCT CASE WHEN ft.movie_id = @f2 THEN ft.user_id END) AS users_film2,
        COUNT(DISTINCT ft.user_id) AS users_total
    FROM Film_Tag ft
    JOIN Tag t ON t.tag_id = ft.tag_id
    WHERE ft.movie_id IN (@f1, @f2)
    GROUP BY t.tag_text
    HAVING
        COUNT(DISTINCT CASE WHEN ft.movie_id = @f1 THEN ft.user_id END) > 0
        AND COUNT(DISTINCT CASE WHEN ft.movie_id = @f2 THEN ft.user_id END) > 0
);
GO

CREATE FUNCTION FilmsSimilaires (@filmId INT, @nbFilms INT)
RETURNS TABLE
AS
RETURN (
    SELECT TOP (@nbFilms)
        f.movie_id,
        f.title,
        COUNT(DISTINCT fg.genre_id) AS genres_communs,
        COUNT(DISTINCT ft.tag_id) AS tags_communs,
        (2 * COUNT(DISTINCT fg.genre_id) + COUNT(DISTINCT ft.tag_id)) AS score_similarite
    FROM Film f
    LEFT JOIN Film_Genre fg
        ON f.movie_id = fg.movie_id
       AND fg.genre_id IN (SELECT genre_id FROM Film_Genre WHERE movie_id = @filmId)
    LEFT JOIN Film_Tag ft
        ON f.movie_id = ft.movie_id
       AND ft.tag_id IN (SELECT tag_id FROM Film_Tag WHERE movie_id = @filmId)
    WHERE f.movie_id <> @filmId
    GROUP BY f.movie_id, f.title
    ORDER BY score_similarite DESC
);
GO

CREATE VIEW RecommandationsParGenre AS
WITH TagsParFilm AS (
    SELECT
        g.name AS genre,
        f.movie_id,
        f.title,
        t.tag_text,
        COUNT(*) AS freq_tag,
        ROW_NUMBER() OVER (
            PARTITION BY g.name, f.movie_id
            ORDER BY COUNT(*) DESC
        ) AS rang_tag
    FROM Genre g
    JOIN Film_Genre fg ON g.genre_id = fg.genre_id
    JOIN Film f ON fg.movie_id = f.movie_id
    JOIN Film_Tag ft ON f.movie_id = ft.movie_id
    JOIN Tag t ON ft.tag_id = t.tag_id
    GROUP BY g.name, f.movie_id, f.title, t.tag_text
),
FilmsClassement AS (
    SELECT
        tf.genre,
        tf.movie_id,
        tf.title,
        COUNT(*) AS nb_tags,
        COUNT(DISTINCT ft.user_id) AS nb_utilisateurs,
        ROW_NUMBER() OVER (
            PARTITION BY tf.genre
            ORDER BY COUNT(*) DESC
        ) AS rang_film
    FROM TagsParFilm tf
    JOIN Film_Tag ft ON tf.movie_id = ft.movie_id
    GROUP BY tf.genre, tf.movie_id, tf.title
)
SELECT
    fc.genre,
    fc.movie_id,
    fc.title,
    fc.nb_tags,
    fc.nb_utilisateurs,
    STRING_AGG(tf.tag_text, ', ') AS top_5_tags
FROM FilmsClassement fc
JOIN TagsParFilm tf
  ON fc.movie_id = tf.movie_id
 AND fc.genre = tf.genre
WHERE fc.rang_film <= 3
  AND tf.rang_tag <= 5
GROUP BY
    fc.genre,
    fc.movie_id,
    fc.title,
    fc.nb_tags,
    fc.nb_utilisateurs;
GO

CREATE PROCEDURE NettoyageTags
AS
BEGIN
    SELECT
        LOWER(LTRIM(RTRIM(tag_text))) AS tag_unifie,
        STRING_AGG(tag_text, ' | ') AS variantes,
        COUNT(*) AS occurrences
    FROM Tag
    GROUP BY LOWER(LTRIM(RTRIM(tag_text)))
    HAVING COUNT(*) > 1;
END;
GO
