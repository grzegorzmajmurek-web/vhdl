library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

-- =============================================================
-- TOP-LEVEL WRAPPER dla DE1-SoC (wersja testowa)
--
-- Schemat sterowania przełącznikami:
--
--   KEY[0] = 1 (nie wciśnięty) -> tryb OPERACJA
--     SW[4:0]  = S_ALU (wybór operacji)
--     SW[5]    = C_in
--     SW[6]    = S_F
--     SW[9:7]  = nieużywane
--
--   KEY[0] = 0 (wciśnięty)     -> tryb DANE
--     SW[9:0]  = BB[9:0]  (BB[15:10] = "000000")
--
--   BC = hardcoded 0x0001
--   KEY[1] = 0 (wciśnięty)     -> reset rejestrów BB i parametrów
--
--   LEDR[9:0]   = Y[9:0]
--   LEDR[10]    = C (carry)
--   LEDR[11]    = Z (zero)
--   LEDR[12]    = S (sign)
--   LEDR[13]    = P (parity)
--   HEX1:HEX0  = Y[15:8] : Y[7:0] w hex
-- =============================================================

entity alu_top is
    Port (
        clk   : in  STD_LOGIC;
        SW    : in  STD_LOGIC_VECTOR(9 downto 0);
        KEY   : in  STD_LOGIC_VECTOR(3 downto 0);   -- active LOW
        LEDR  : out STD_LOGIC_VECTOR(13 downto 0);
        HEX0  : out STD_LOGIC_VECTOR(6 downto 0);   -- active LOW
        HEX1  : out STD_LOGIC_VECTOR(6 downto 0)
    );
end alu_top;

architecture Behavioral of alu_top is

    -- --------------------------------------------------------
    -- Komponent ALU
    -- --------------------------------------------------------
    component alu is
        Port (
            clk   : in  STD_LOGIC;
            BB    : in  STD_LOGIC_VECTOR(15 downto 0);
            BC    : in  STD_LOGIC_VECTOR(15 downto 0);
            S_ALU : in  STD_LOGIC_VECTOR(4 downto 0);
            S_F   : in  STD_LOGIC;
            C_in  : in  STD_LOGIC;
            Y     : out STD_LOGIC_VECTOR(15 downto 0);
            C     : out STD_LOGIC;
            Z     : out STD_LOGIC;
            S     : out STD_LOGIC;
            P     : out STD_LOGIC
        );
    end component;

    -- --------------------------------------------------------
    -- Rejestry zatrzaskujące wartości między trybami
    -- --------------------------------------------------------
    signal reg_BB    : STD_LOGIC_VECTOR(15 downto 0) := (others => '0');
    signal reg_S_ALU : STD_LOGIC_VECTOR(4 downto 0)  := (others => '0');
    signal reg_C_in  : STD_LOGIC := '0';
    signal reg_S_F   : STD_LOGIC := '0';

    -- --------------------------------------------------------
    -- Sygnały wyjściowe ALU
    -- --------------------------------------------------------
    signal alu_Y : STD_LOGIC_VECTOR(15 downto 0);
    signal alu_C : STD_LOGIC;
    signal alu_Z : STD_LOGIC;
    signal alu_S : STD_LOGIC;
    signal alu_P : STD_LOGIC;

    -- --------------------------------------------------------
    -- BC hardcoded = 0x0001
    -- --------------------------------------------------------
    constant BC_CONST : STD_LOGIC_VECTOR(15 downto 0) := x"0001";

    -- --------------------------------------------------------
    -- Funkcja: koder 7-segmentowy (active LOW)
    -- --------------------------------------------------------
    function to_7seg(nibble : STD_LOGIC_VECTOR(3 downto 0))
        return STD_LOGIC_VECTOR is
    begin
        case nibble is
            when "0000" => return "1000000"; -- 0
            when "0001" => return "1111001"; -- 1
            when "0010" => return "0100100"; -- 2
            when "0011" => return "0110000"; -- 3
            when "0100" => return "0011001"; -- 4
            when "0101" => return "0010010"; -- 5
            when "0110" => return "0000010"; -- 6
            when "0111" => return "1111000"; -- 7
            when "1000" => return "0000000"; -- 8
            when "1001" => return "0010000"; -- 9
            when "1010" => return "0001000"; -- A
            when "1011" => return "0000011"; -- B
            when "1100" => return "1000110"; -- C
            when "1101" => return "0100001"; -- D
            when "1110" => return "0000110"; -- E
            when "1111" => return "0001110"; -- F
            when others => return "1111111"; -- blank
        end case;
    end function;

begin

    -- --------------------------------------------------------
    -- Instancja ALU
    -- --------------------------------------------------------
    U_ALU : alu
        port map (
            clk   => clk,
            BB    => reg_BB,
            BC    => BC_CONST,
            S_ALU => reg_S_ALU,
            S_F   => reg_S_F,
            C_in  => reg_C_in,
            Y     => alu_Y,
            C     => alu_C,
            Z     => alu_Z,
            S     => alu_S,
            P     => alu_P
        );

    -- --------------------------------------------------------
    -- Zatrzaskiwanie wartości ze SW na zbocze clk
    -- KEY[0] = 0 -> tryb DANE  (wciśnięty)
    -- KEY[0] = 1 -> tryb OPERACJA
    -- KEY[1] = 0 -> reset
    -- --------------------------------------------------------
    process(clk)
    begin
        if rising_edge(clk) then
            if KEY(1) = '0' then
                -- Reset
                reg_BB    <= (others => '0');
                reg_S_ALU <= (others => '0');
                reg_C_in  <= '0';
                reg_S_F   <= '0';
            elsif KEY(0) = '0' then
                -- Tryb DANE: SW[9:0] -> BB[9:0], górne bity = 0
                reg_BB <= "000000" & SW(9 downto 0);
            else
                -- Tryb OPERACJA: SW[4:0]=S_ALU, SW[5]=C_in, SW[6]=S_F
                reg_S_ALU <= SW(4 downto 0);
                reg_C_in  <= SW(5);
                reg_S_F   <= SW(6);
            end if;
        end if;
    end process;

    -- --------------------------------------------------------
    -- Wyjścia LED
    -- --------------------------------------------------------
    LEDR(9 downto 0)  <= alu_Y(9 downto 0);
    LEDR(10)          <= alu_C;
    LEDR(11)          <= alu_Z;
    LEDR(12)          <= alu_S;
    LEDR(13)          <= alu_P;

    -- --------------------------------------------------------
    -- Wyświetlacze 7-segmentowe: HEX1=Y[15:8], HEX0=Y[7:0]
    -- --------------------------------------------------------
    HEX0 <= to_7seg(alu_Y(3 downto 0));
    HEX1 <= to_7seg(alu_Y(7 downto 4));

end Behavioral;
