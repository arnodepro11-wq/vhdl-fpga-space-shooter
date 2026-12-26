library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.numeric_std.all;

entity Opgave7 is
  Port (Clk : in std_logic;
        Reset : in std_logic; --BTNU om nieuw spel te starten
        BTNL : in std_logic;
        BTNR : in std_logic;
        BTNC : in std_logic;
        R : out std_logic_vector(3 downto 0);
        G : out std_logic_vector(3 downto 0);
        B : out std_logic_vector(3 downto 0);
        HSync : out std_logic;
        VSync : out std_logic;
        LED : out std_logic_vector(15 downto 0);
        Cathodes : out std_logic_vector(7 downto 0);
        Anodes : out std_logic_vector(7 downto 0));
end Opgave7;

architecture RTL of Opgave7 is
    -- Tellers voor Clock Enables (100 MHz = 100.000.000 tikken/sec)
    signal CntPixel : integer range 0 to 3 := 0; -- 25 MHz (VGA)
    signal PixelEn : std_logic := '0';
    signal CntGame : integer range 0 to 999999 := 0; -- 100 Hz (Spelsnelheid)
    signal GameEn : std_logic := '0';
    signal CntDisp : integer range 0 to 99999 := 0; -- 1 kHz (7-segment refresh)
    signal DispEn : std_logic := '0';
    -- Variabele snelheid voor looplicht en alien
    signal CntLed : integer range 0 to 12499999 := 0;
    signal LedLimit : integer range 1000000 to 12499999 := 12499999; -- Start op +/- 8 Hz
    signal LedLimit_u : unsigned(23 downto 0); -- 24-bit unsigned versie van LedLimit
    signal LedEn : std_logic := '0';
    -- Leds
    signal LedPos : integer range 0 to 15 := 15; -- Start links (LED 15)
    signal LedDir : std_logic := '0'; -- '0' = naar rechts (15->0), '1' = naar links (0->15)
    -- Spelobjecten (coördinaten zijn steeds de linkerbovenhoek van de rechthoek)
    signal KanonX : integer range 0 to 639 :=300;
    constant KANON_Y : integer := 455;
    constant KANON_B : integer := 40;
    constant KANON_H : integer := 10;
    signal KogelActief : std_logic := '0';
    signal KogelX : integer range 0 to 639 := 0;
    signal KogelY : integer range 0 to 479 := 0;
    constant KOGEL_B : integer := 4;
    constant KOGEL_H : integer := 10;
    signal AlienX : integer range 0 to 639 := 50;
    signal AlienY : integer range 0 to 479 := 20;
    signal AlienDir : std_logic := '1'; -- '1' = rechts, '0' = links
    constant ALIEN_B : integer := 30;
    constant ALIEN_H : integer := 20;
    -- Spelstatus
    signal Levens : integer range 0 to 3 := 3;
    signal Score1000 : integer range 0 to 9 := 0; -- Duizendtallen (Display 7)
    signal Score100 : integer range 0 to 9 := 0; -- Honderdtallen (Display 6)
    signal Score10 : integer range 0 to 9 := 0; -- Tientallen (Display 5)
    signal Score1 : integer range 0 to 9 := 0; -- Eenheden (Display 4)
    signal GameOver : std_logic := '0';
    -- VGA
    signal HTeller : integer range 0 to 799 := 0;
    signal VTeller : integer range 0 to 524 := 0;
    -- 7-segment display
    signal DigitSel : integer range 0 to 7 := 0;
    signal HuidigCijfer : integer range 0 to 15 := 0; -- 0..9 voor cijfers, 10..14 voor letters, 15 voor UIT
begin
    
    LedLimit_u <= to_unsigned(LedLimit, 24);
    
    p_ClockEnables : process(Clk)
    begin
        if rising_edge(Clk) then
            -- VGA Pixel Enable (25 MHz = elke 4 kloktikken)
            if CntPixel = 3 then
                CntPixel <= 0;
                PixelEn <= '1';
            else
                CntPixel <= CntPixel + 1;
                PixelEn <= '0';
            end if;
            -- Spel Enable (100 Hz = elke 1.000.000 kloktikken = 10 ms)
            if CntGame = 999999 then
                CntGame <= 0;
                GameEn <= '1';
            else
                CntGame <= CntGame + 1;
                GameEn <= '0';
            end if;
            -- 7-Segment Display multiplex Enable (1 kHz = elke 100.000 tikken = 1 ms)
            if CntDisp = 99999 then
                CntDisp <= 0;
                DispEn <= '1';
            else
                CntDisp <= CntDisp + 1;
                DispEn <= '0';
            end if;
            -- Looplicht Enable (begint traag op 125 ms, wordt sneller via LedLimit)
            if CntLed >= LedLimit then
                CntLed <= 0;
                LedEn <= '1';
            else
                CntLed <= CntLed + 1;
                LedEn <= '0';
            end if;
        end if;
    end process p_ClockEnables;

    p_Looplicht : process(Clk)
    begin
        if rising_edge(Clk) then
            if Reset = '1' then
                LedPos <= 15;
                LedDir <= '0';
                LedLimit <= 12499999; -- Reset snelheid naar startwaarde
            elsif LedEn = '1' then
                if LedDir = '0' then -- Beweegt naar rechts (15 -> 0)
                    if LedPos = 0 then
                        LedPos <= 1;
                        LedDir <= '1'; -- Keer om naar links
                        -- uiteinde bereikt: verhoog snelheid (verlaag LedLimit met 10%, met een minimum)
                        if LedLimit > 2000000 then
                            LedLimit <= LedLimit - to_integer(LedLimit_u(23 downto 3));
                        end if;
                    else
                        LedPos <= LedPos - 1;
                    end if;
                else -- Beweegt naar links (0 -> 15)
                    if LedPos = 15 then
                        LedPos <= 14;
                        LedDir <= '0'; -- Keer om naar rechts
                        if LedLimit > 2000000 then
                            LedLimit <= LedLimit - to_integer(LedLimit_u(23 downto 3));
                        end if;
                    else
                        LedPos <= LedPos + 1;
                    end if;
                end if;
            end if;
        end if;
    end process p_Looplicht;
    
    -- Combinatorisch decoderen van LedPos (0..15) naar 16-bit LED vector
    p_LedDecode : process(LedPos)
    begin
        LED <= (others => '0'); -- Standaard alle LED's uit (voorkomt latches!)
        LED(LedPos) <= '1'; -- Zet enkel de actieve Led aan
    end process p_LedDecode;
    
    p_GameLogic : process(Clk)
    begin
        if rising_edge(Clk) then
            if Reset = '1' then
                KanonX <= 300;
                KogelActief <= '0';
                AlienX <= 50;
                AlienY <= 20;
                AlienDir <= '1';
                Levens <= 3;
                Score1000 <= 0;
                Score100 <= 0;
                Score10 <= 0;
                Score1 <= 0;
                GameOver <= '0';
            elsif Levens = 0 then
                GameOver <= '1'; -- Bevries het spel bij Game Over
            else
                -- Kanon & Kogel bewegen op vaste 100 Hz (GameEN) zodat besturing altijd soepel blijft
                if GameEn = '1' then
                    -- Beweging links/rechts met randcontrole (binnen het 1px kader)
                    if BTNL = '1' and KanonX > 4 then
                        KanonX <= KanonX - 3;
                    elsif BTNR = '1' and KanonX < (638 - KANON_B) then
                        KanonX <= KanonX + 3;
                    end if;
                    -- Kogel afvuren (alleen als er nog geen kogel op het scherm is)
                    if BTNC = '1' and KogelActief = '0' then
                        KogelActief <= '1';
                        KogelX <= KanonX + (KANON_B / 2) - (KOGEL_B / 2); -- Midden boven kanon
                        KogelY <= KANON_Y - KOGEL_H;
                    end if;
                    -- Kogel omhoog laten vliegen & botsing (collision detection) controleren
                    if KogelActief = '1' then
                        -- Check botsing tussen rechthoek Kogel en rechthoek Alien (AABB collision)
                        if (KogelX + KOGEL_B >= AlienX) and (KogelX <= AlienX + ALIEN_B) and (KogelY + KOGEL_H >= AlienY) and (KogelY <= AlienY + ALIEN_H) then
                            KogelActief <= '0'; -- Kogel verdwijnt
                            AlienX <= 50; -- Alien begint terug bovenaan 
                            AlienY <= 20;
                            if Score10 < 9 then
                                Score10 <= Score10 + 1; -- Score verhogen
                            else
                                Score10 <= 0;
                                if Score100 < 9 then
                                    Score100 <= Score100 + 1;
                                else
                                    Score100 <= 0;
                                    if Score1000 < 9 then
                                        Score1000 <= Score1000 + 1;
                                    else
                                        -- Maximumscore 9990 bereikt: houd vast op 9999
                                        Score1000 <= 9;
                                        Score100 <= 9;
                                        Score10 <= 9;
                                        Score1 <= 9;
                                    end if;
                                end if;
                            end if;
                        -- Check of kogel bovenaan uit beeld vliegt
                        elsif KogelY <= 5 then
                            KogelActief <= '0';
                        else
                            KogelY <= KogelY - 5; -- Kogel beweegt omhoog
                        end if;
                    end if;
                end if;
                -- Alien beweegt op het variabele ritme van het looplicht (LedEn)
                if LedEn = '1' then
                    if AlienDir = '1' then -- Beweegt naar rechts
                        if AlienX + ALIEN_B >= 630 then
                            AlienDir <= '0';
                            AlienY <= AlienY + ALIEN_H; -- Schuif eigen hoogte naar beneden
                        else
                            AlienX <= AlienX + 8;
                        end if;
                    else -- Beweeg naar links
                        if AlienX <= 10 then
                            AlienDir <= '1';
                            AlienY <= AlienY + ALIEN_H;
                        else
                            AlienX <= AlienX - 8;
                        end if;
                    end if;
                    -- Check of alien onderaan het scherm is
                    if AlienY + ALIEN_H >= KANON_Y then
                        AlienX <= 50;
                        AlienY <= 20;
                        if Levens > 0 then
                            Levens <= Levens - 1;
                        end if;
                    end if;
                end if;
            end if;
        end if;
    end process p_GameLogic;
    
    -- VGA Tellers (25 MHz via PixelEn)
    p_VgaTeller : process(Clk)
    begin
        if rising_edge(Clk) then
            if PixelEn = '1' then
                if HTeller < 799 then
                    HTeller <= HTeller + 1;
                else
                    HTeller <= 0;
                    if VTeller < 524 then
                        VTeller <= VTeller + 1;
                    else
                        VTeller <= 0;
                    end if;
                end if;
            end if;
        end if;
    end process p_VgaTeller;
    
    -- Synchronisatiesignalen (exact zoals Opgave 6)
    HSync <= '0' when (HTeller >= 656 and HTeller < 752) else '1';
    VSync <= '0' when (VTeller >= 490 and VTeller < 492) else '1';
    
    -- Combinatorisch kleuren bepalen per pixel (prioriteit van boven naar beneden!)
    p_Kleuren : process (HTeller, VTeller, KanonX, KogelActief, KogelX, KogelY, AlienX, AlienY)
    begin
        -- Standaard zwart (ook verplicht buiten het zichtbare gebied >= 640 of >= 480!)
        R <= "0000";
        G <= "0000";
        B <= "0000";
        if HTeller < 640 and VTeller < 480 then
            -- Rood kader van exact 1 pixel breed op de buitenste rand (0,0) tot (639, 479)
            if HTeller = 0 or HTeller = 639 or Vteller = 0 or VTeller = 479 then
                R <= "1111";
                G <= "0000";
                B <= "0000";
            -- Alien (groen)
            elsif (HTeller >= AlienX and HTeller < AlienX + ALIEN_B) and (VTeller >= AlienY and VTeller < AlienY + ALIEN_H) then
                R <= "0000";
                G <= "1111";
                B <= "0000";
            -- Kanon (paars)
            elsif (HTeller >= KanonX and HTeller < KanonX + KANON_B) and (VTeller >= KANON_Y and VTeller < KANON_Y + KANON_H) then
                R <= "1111";
                G <= "0000";
                B <= "1111";
            -- Kogel (alleen tekenen als KogelActief = '1', bijv. wit)
            elsif KogelActief = '1' and (HTeller >= KogelX and HTeller < KogelX + KOGEL_B) and (VTeller >= KogelY and VTeller < KogelY + KOGEL_H)then
                R <= "1111";
                G <= "1111";
                B <= "1111";
            end if;
        end if;
    end process p_Kleuren;
    
    -- Multiplexer teller (loopt op 1 kHz via Disp En door alle 8 displays)
    p_DispMux : process (Clk)
    begin
        if rising_edge(Clk) then
            if DispEn = '1' then
                if DigitSel = 7 then
                    DigitSel <= 0;
                else
                    DigitSel <= DigitSel + 1;
                end if;
            end if;
        end if;
    end process p_DispMux;
    
    -- Bepaal welk cijfer op het huidige actieve display moet verschijnen
    p_DispData : process(DigitSel, Score1000, Score100, Score10, Score1, Levens, GameOver)
    begin
        Anodes <= "11111111"; -- Standaard alle displays uit (active-low)
        Anodes(DigitSel) <= '0'; -- Zet enkel het gekozen display aan
        
        if GameOver = '1' then
            -- Toon "GAMEOVER" van links (DigitSel 7) naar rechts (DigitSel 0)
            case DigitSel is
                when 7 => HuidigCijfer <= 10; -- G
                when 6 => HuidigCijfer <= 11; -- A
                when 5 => HuidigCijfer <= 12; -- M
                when 4 => HuidigCijfer <= 13; -- E
                when 3 => HuidigCijfer <= 0; -- O (0)
                when 2 => HuidigCijfer <= 14; -- V
                when 1 => HuidigCijfer <= 13; -- E
                when 0 => HuidigCijfer <= 11; -- R (A)
                when others => HuidigCijfer <= 15; -- uit
            end case;
        else
            -- Normaal spel: Score links (7..4), midden uit (3..1), Levens rechts (0)
            case DigitSel is
                when 7 => HuidigCijfer <= Score1000; -- Duizendtalen
                when 6 => HuidigCijfer <= Score100; -- Honderdtallen 
                when 5 => HuidigCijfer <= Score10; -- Tientallen
                when 4 => HuidigCijfer <= Score1; -- Eenheden
                when 0 => Huidigcijfer <= Levens; -- Levens
                when others => HuidigCijfer <= 15;
            end case;
        end if;
    end process p_DispData;
    
    p_SevenSeg : process(HuidigCijfer)
    begin
        case HuidigCijfer is
            when 0 => Cathodes <= "00000011"; -- 0
            when 1 => Cathodes <= "10011111"; -- 1
            when 2 => Cathodes <= "00100101"; -- 2
            when 3 => Cathodes <= "00001101"; -- 3
            when 4 => Cathodes <= "10011001"; -- 4
            when 5 => Cathodes <= "01001001"; -- 5
            when 6 => Cathodes <= "01000001"; -- 6
            when 7 => Cathodes <= "00011111"; -- 7
            when 8 => Cathodes <= "00000001"; -- 8
            when 9 => Cathodes <= "00001001"; -- 9
            when 10 => Cathodes <= "01000011"; -- G
            when 11 => Cathodes <= "00010001"; -- A / R
            when 12 => Cathodes <= "00010011"; -- M
            when 13 => Cathodes <= "01100001"; -- E
            when 14 => Cathodes <= "10000011"; -- V
            when others => Cathodes <= "11111111"; -- Alles uit (15)
        end case;
    end process p_SevenSeg;
    
end RTL;
